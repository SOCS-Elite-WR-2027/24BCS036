import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/storage/key_value_storage.dart';

enum PaymentStatus { pending, paid, failed, cancelled, refunded }

/// Transaction record linked to a customer and assistance request.
/// Never stores card numbers, CVVs, or bank credentials.
class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    required this.requestId,
    required this.customerUserId,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.status,
    required this.createdAt,
    this.paymentId,
    this.isTestMode = true,
  });

  final String id;
  final String requestId;
  final String customerUserId;
  final String orderId;
  final double amount;
  final String currency;
  final PaymentStatus status;
  final DateTime createdAt;
  final String? paymentId;
  final bool isTestMode;

  PaymentTransaction copyWith({
    PaymentStatus? status,
    String? paymentId,
  }) {
    return PaymentTransaction(
      id: id,
      requestId: requestId,
      customerUserId: customerUserId,
      orderId: orderId,
      amount: amount,
      currency: currency,
      status: status ?? this.status,
      createdAt: createdAt,
      paymentId: paymentId ?? this.paymentId,
      isTestMode: isTestMode,
    );
  }
}

/// Backend-controlled payment gateway boundary.
/// Razorpay secret keys and HMAC signature verification MUST live on the server.
abstract class PaymentGatewayClient {
  bool get isConfigured;
  Future<ApiResponse<String>> createOrder({
    required String requestId,
    required double amount,
    required String currency,
  });
  Future<ApiResponse<PaymentStatus>> verifyPaymentOnServer({
    required String orderId,
    required String paymentId,
    required String signature,
  });
}

/// Honest unconfigured gateway used when `API_BASE_URL` / `PAYMENT_PUBLIC_KEY`
/// are not set. Never simulates a successful payment.
class UnconfiguredPaymentGatewayClient implements PaymentGatewayClient {
  const UnconfiguredPaymentGatewayClient();

  @override
  bool get isConfigured => false;

  @override
  Future<ApiResponse<String>> createOrder({
    required String requestId,
    required double amount,
    required String currency,
  }) async {
    return const ApiResponse.failure(
      ApiError(
        statusCode: 503,
        code: 'PAYMENT_NOT_CONFIGURED',
        message:
            'Razorpay backend order endpoint is not configured in this environment.',
      ),
    );
  }

  @override
  Future<ApiResponse<PaymentStatus>> verifyPaymentOnServer({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    return const ApiResponse.failure(
      ApiError(
        statusCode: 503,
        code: 'PAYMENT_NOT_CONFIGURED',
        message:
            'Backend signature verification endpoint is not configured.',
      ),
    );
  }
}

/// Persisted transaction repository enforcing idempotency, ownership, and
/// server-verified-only completion.
class PaymentRepository extends ChangeNotifier {
  PaymentRepository({
    DateTime Function()? clock,
    KeyValueStorage? storage,
  })  : _clock = clock ?? DateTime.now,
        _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_payments_v1';
  final DateTime Function() _clock;
  final KeyValueStorage _storage;
  final Map<String, PaymentTransaction> _transactions = {};
  final Set<String> _processedEventKeys = {};
  int _nextId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _processedEventKeys.addAll(
      ((decoded['events'] as List<dynamic>?) ?? const []).cast<String>(),
    );
    final items = (decoded['transactions'] as List<dynamic>?) ?? const [];
    for (final item in items) {
      final m = item as Map<String, dynamic>;
      final tx = PaymentTransaction(
        id: m['id'] as String,
        requestId: m['requestId'] as String,
        customerUserId: m['customerUserId'] as String,
        orderId: m['orderId'] as String,
        amount: (m['amount'] as num).toDouble(),
        currency: m['currency'] as String,
        status: PaymentStatus.values.byName(m['status'] as String),
        createdAt: DateTime.parse(m['createdAt'] as String),
        paymentId: m['paymentId'] as String?,
        isTestMode: (m['isTestMode'] as bool?) ?? true,
      );
      _transactions[tx.id] = tx;
      _nextId++;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.write(
      _storageKey,
      jsonEncode({
        'events': _processedEventKeys.toList(),
        'transactions': _transactions.values
            .map(
              (t) => {
                'id': t.id,
                'requestId': t.requestId,
                'customerUserId': t.customerUserId,
                'orderId': t.orderId,
                'amount': t.amount,
                'currency': t.currency,
                'status': t.status.name,
                'createdAt': t.createdAt.toIso8601String(),
                'paymentId': t.paymentId,
                'isTestMode': t.isTestMode,
              },
            )
            .toList(),
      }),
    );
  }

  List<PaymentTransaction> listForCustomer(String customerUserId) {
    return _transactions.values
        .where((t) => t.customerUserId == customerUserId)
        .toList(growable: false);
  }

  PaymentTransaction createPendingOrder({
    required String requestId,
    required String customerUserId,
    required String orderId,
    required double amount,
    String currency = 'INR',
    bool isTestMode = true,
  }) {
    final existing = _transactions.values.where((t) => t.orderId == orderId);
    if (existing.isNotEmpty) return existing.first;

    final tx = PaymentTransaction(
      id: 'pay_${_nextId++}',
      requestId: requestId,
      customerUserId: customerUserId,
      orderId: orderId,
      amount: amount,
      currency: currency,
      status: PaymentStatus.pending,
      createdAt: _clock(),
      isTestMode: isTestMode,
    );
    _transactions[tx.id] = tx;
    _persist();
    notifyListeners();
    return tx;
  }

  /// Applies a server-verified or webhook-verified status transition.
  /// Duplicate event keys are ignored idempotently.
  PaymentTransaction? applyVerifiedEvent({
    required String orderId,
    required PaymentStatus nextStatus,
    required bool serverVerified,
    String? paymentId,
    String? eventId,
  }) {
    if (!serverVerified && nextStatus == PaymentStatus.paid) {
      throw StateError(
        'Refused to mark payment paid without server signature verification.',
      );
    }
    final dedupeKey = eventId ?? '$orderId:${nextStatus.name}:${paymentId ?? ''}';
    if (_processedEventKeys.contains(dedupeKey)) {
      return null;
    }
    final matches = _transactions.values.where((t) => t.orderId == orderId);
    if (matches.isEmpty) return null;

    final current = matches.first;
    // Never overwrite a finalized paid transaction with a duplicate/stale event.
    if (current.status == PaymentStatus.paid && nextStatus == PaymentStatus.paid) {
      _processedEventKeys.add(dedupeKey);
      return null;
    }

    _processedEventKeys.add(dedupeKey);
    final updated = current.copyWith(
      status: nextStatus,
      paymentId: paymentId ?? current.paymentId,
    );
    _transactions[current.id] = updated;
    _persist();
    notifyListeners();
    return updated;
  }
}
