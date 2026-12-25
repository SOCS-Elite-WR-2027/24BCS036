import 'package:breakdown_buddy/features/contacts/emergency_contacts.dart';
import 'package:breakdown_buddy/features/driver/driver_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emergency contacts enforce ownership and phone validation', () {
    final repo = EmergencyContactsRepository();
    expect(
      () => repo.addContact(
        actingUserId: 'u1',
        name: 'Mom',
        phoneNumber: 'invalid',
      ),
      throwsArgumentError,
    );

    final c = repo.addContact(
      actingUserId: 'u1',
      name: 'Mom',
      phoneNumber: '+91 9876543210',
      relationship: 'Family',
    );
    expect(repo.listForUser('u1').length, 1);
    expect(repo.listForUser('u2'), isEmpty);

    expect(
      () => repo.removeContact(actingUserId: 'u2', contactId: c.id),
      throwsA(isA<OwnershipException>()),
    );

    repo.removeContact(actingUserId: 'u1', contactId: c.id);
    expect(repo.listForUser('u1'), isEmpty);
  });
}
