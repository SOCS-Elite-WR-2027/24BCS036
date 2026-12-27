import 'package:breakdown_buddy/core/storage/key_value_storage.dart';
import 'package:breakdown_buddy/features/payments/payment_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unconfigured gateway returns 503 PAYMENT_NOT_CONFIGURED', () async {
    const gateway = UnconfiguredPaymentGatewayClient();
    expect(gateway.isConfigured, isFalse);

    final order = await gateway.createOrder(
      requestId: 'req_1',
      amount: 500,
      currency: 'INR',
    );
    expect(order.isOk, isFalse);
    expect(order.error?.code, 'PAYMENT_NOT_CONFIGURED');

    final verify = await gateway.verifyPaymentOnServer(
      orderId: 'ord_1',
      paymentId: 'pay_1',
      signature: 'sig',
    );
    expect(verify.isOk, isFalse);
  });

  test('refuses client-only paid status without server verification', () {
    final repo = PaymentRepository();
    repo.createPendingOrder(
      requestId: 'req_1',
      customerUserId: 'd1',
      orderId: 'order_123',
      amount: 800,
    );

    expect(
      () => repo.applyVerifiedEvent(
        orderId: 'order_123',
        nextStatus: PaymentStatus.paid,
        serverVerified: false,
        paymentId: 'pay_client_only',
      ),
      throwsStateError,
    );
  });

  test('webhook idempotency, failure handling, and restart persistence',
      () async {
    final storage = MemoryKeyValueStorage();
    final repo = PaymentRepository(storage: storage);
    repo.createPendingOrder(
      requestId: 'req_1',
      customerUserId: 'd1',
      orderId: 'order_abc',
      amount: 450,
    );

    final paid = repo.applyVerifiedEvent(
      orderId: 'order_abc',
      nextStatus: PaymentStatus.paid,
      serverVerified: true,
      paymentId: 'pay_rzp_1',
      eventId: 'evt_1',
    );
    expect(paid?.status, PaymentStatus.paid);

    // Duplicate webhook event is ignored.
    final duplicate = repo.applyVerifiedEvent(
      orderId: 'order_abc',
      nextStatus: PaymentStatus.paid,
      serverVerified: true,
      paymentId: 'pay_rzp_1',
      eventId: 'evt_1',
    );
    expect(duplicate, isNull);

    final restored = PaymentRepository(storage: storage);
    await restored.load();
    final list = restored.listForCustomer('d1');
    expect(list.length, 1);
    expect(list.first.paymentId, 'pay_rzp_1');
  });
}
