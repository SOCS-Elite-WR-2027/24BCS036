import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/storage/key_value_storage.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';

enum NotificationEventType {
  requestReceived,
  providerAssigned,
  statusUpdated,
  serviceCompleted,
}

class AssistanceNotification {
  const AssistanceNotification({
    required this.id,
    required this.recipientUserId,
    required this.requestId,
    required this.eventType,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String recipientUserId;
  final String requestId;
  final NotificationEventType eventType;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  AssistanceNotification markRead() => AssistanceNotification(
        id: id,
        recipientUserId: recipientUserId,
        requestId: requestId,
        eventType: eventType,
        title: title,
        body: body,
        createdAt: createdAt,
        isRead: true,
      );
}

/// In-app notification center with deduplication, persistence via
/// [KeyValueStorage], and privacy-safe previews.
/// Remote push delivery requires configuring PUSH_PROVIDER / PUSH_PROJECT_ID.
class NotificationService extends ChangeNotifier {
  NotificationService({
    DateTime Function()? clock,
    KeyValueStorage? storage,
  })  : _clock = clock ?? DateTime.now,
        _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_notifications_v1';
  final DateTime Function() _clock;
  final KeyValueStorage _storage;
  final List<AssistanceNotification> _items = [];
  final Set<String> _dedupeKeys = {};
  int _nextId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final keys = (decoded['dedupeKeys'] as List<dynamic>?) ?? const [];
    _dedupeKeys.addAll(keys.cast<String>());
    final items = (decoded['items'] as List<dynamic>?) ?? const [];
    for (final item in items) {
      final m = item as Map<String, dynamic>;
      _items.add(
        AssistanceNotification(
          id: m['id'] as String,
          recipientUserId: m['recipientUserId'] as String,
          requestId: m['requestId'] as String,
          eventType:
              NotificationEventType.values.byName(m['eventType'] as String),
          title: m['title'] as String,
          body: m['body'] as String,
          createdAt: DateTime.parse(m['createdAt'] as String),
          isRead: (m['isRead'] as bool?) ?? false,
        ),
      );
      _nextId++;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.write(
      _storageKey,
      jsonEncode({
        'dedupeKeys': _dedupeKeys.toList(),
        'items': _items
            .map(
              (n) => {
                'id': n.id,
                'recipientUserId': n.recipientUserId,
                'requestId': n.requestId,
                'eventType': n.eventType.name,
                'title': n.title,
                'body': n.body,
                'createdAt': n.createdAt.toIso8601String(),
                'isRead': n.isRead,
              },
            )
            .toList(),
      }),
    );
  }

  bool get isPushProviderConfigured => false;

  /// Emits a privacy-safe notification (never includes coordinates or phones).
  AssistanceNotification? emit({
    required String recipientUserId,
    required String requestId,
    required NotificationEventType eventType,
    String? customDedupeSuffix,
  }) {
    final key =
        '$recipientUserId|$requestId|${eventType.name}|${customDedupeSuffix ?? ''}';
    if (_dedupeKeys.contains(key)) return null;
    _dedupeKeys.add(key);

    final (title, body) = switch (eventType) {
      NotificationEventType.requestReceived => (
          'Request received',
          'Your roadside request $requestId was received and is awaiting a provider.',
        ),
      NotificationEventType.providerAssigned => (
          'Provider assigned',
          'A verified provider accepted request $requestId. Open the app for details.',
        ),
      NotificationEventType.statusUpdated => (
          'Request updated',
          'The status of request $requestId has changed. Open the app to view progress.',
        ),
      NotificationEventType.serviceCompleted => (
          'Service completed',
          'Request $requestId has been marked complete.',
        ),
    };

    final n = AssistanceNotification(
      id: 'ntf_${_nextId++}',
      recipientUserId: recipientUserId,
      requestId: requestId,
      eventType: eventType,
      title: title,
      body: body,
      createdAt: _clock(),
    );
    _items.insert(0, n);
    _persist();
    notifyListeners();
    return n;
  }

  List<AssistanceNotification> listForUser(String actingUserId) {
    return _items
        .where((n) => n.recipientUserId == actingUserId)
        .toList(growable: false);
  }

  void markRead({
    required String actingUserId,
    required String notificationId,
  }) {
    final index = _items.indexWhere(
      (n) => n.id == notificationId && n.recipientUserId == actingUserId,
    );
    if (index == -1) return;
    _items[index] = _items[index].markRead();
    _persist();
    notifyListeners();
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.authController,
    required this.notificationService,
  });

  final AuthController authController;
  final NotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListenableBuilder(
        listenable: notificationService,
        builder: (context, _) {
          final items = notificationService.listForUser(uid);
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.notifications_none,
              title: 'No notifications yet',
              message:
                  'In-app status updates appear here. Remote push requires provider setup.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            itemCount: items.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppTokens.spaceSm),
            itemBuilder: (context, index) {
              final n = items[index];
              return AppCard(
                onTap: () => notificationService.markRead(
                  actingUserId: uid,
                  notificationId: n.id,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          n.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (!n.isRead)
                          const StatusBadge(
                            label: 'New',
                            tone: StatusTone.info,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    Text(n.body),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
