import 'package:breakdown_buddy/features/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('notifications deduplicate and isolate recipients', () {
    final service = NotificationService();
    final first = service.emit(
      recipientUserId: 'u1',
      requestId: 'req_1',
      eventType: NotificationEventType.providerAssigned,
    );
    final duplicate = service.emit(
      recipientUserId: 'u1',
      requestId: 'req_1',
      eventType: NotificationEventType.providerAssigned,
    );

    expect(first, isNotNull);
    expect(duplicate, isNull);
    expect(service.listForUser('u1').length, 1);
    expect(service.listForUser('u2'), isEmpty);

    service.markRead(actingUserId: 'u1', notificationId: first!.id);
    expect(service.listForUser('u1').first.isRead, isTrue);
  });
}
