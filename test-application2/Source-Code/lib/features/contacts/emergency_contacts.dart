import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/storage/key_value_storage.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../driver/driver_models.dart';

class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.ownerUserId,
    required this.name,
    required this.phoneNumber,
    this.relationship = '',
  });

  final String id;
  final String ownerUserId;
  final String name;
  final String phoneNumber;
  final String relationship;
}

/// Private user-managed emergency contacts persisted via [KeyValueStorage].
/// Never calls or messages automatically.
class EmergencyContactsRepository extends ChangeNotifier {
  EmergencyContactsRepository({KeyValueStorage? storage})
      : _storage = storage ?? MemoryKeyValueStorage();

  static const String _storageKey = 'bb_emergency_contacts_v1';
  final KeyValueStorage _storage;
  final Map<String, EmergencyContact> _contacts = {};
  int _nextId = 1;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final list = jsonDecode(raw) as List<dynamic>;
    for (final item in list) {
      final m = item as Map<String, dynamic>;
      final c = EmergencyContact(
        id: m['id'] as String,
        ownerUserId: m['ownerUserId'] as String,
        name: m['name'] as String,
        phoneNumber: m['phoneNumber'] as String,
        relationship: (m['relationship'] as String?) ?? '',
      );
      _contacts[c.id] = c;
      _nextId++;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.write(
      _storageKey,
      jsonEncode(
        _contacts.values
            .map(
              (c) => {
                'id': c.id,
                'ownerUserId': c.ownerUserId,
                'name': c.name,
                'phoneNumber': c.phoneNumber,
                'relationship': c.relationship,
              },
            )
            .toList(),
      ),
    );
  }

  List<EmergencyContact> listForUser(String actingUserId) {
    return _contacts.values
        .where((c) => c.ownerUserId == actingUserId)
        .toList(growable: false);
  }

  EmergencyContact addContact({
    required String actingUserId,
    required String name,
    required String phoneNumber,
    String relationship = '',
  }) {
    final cleanName = name.trim();
    final cleanPhone = phoneNumber.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Contact name is required.');
    }
    if (!RegExp(r'^[+0-9()\-\s]{7,20}$').hasMatch(cleanPhone)) {
      throw ArgumentError('Enter a valid phone number.');
    }
    final id = 'cnt_${_nextId++}';
    final contact = EmergencyContact(
      id: id,
      ownerUserId: actingUserId,
      name: cleanName,
      phoneNumber: cleanPhone,
      relationship: relationship.trim(),
    );
    _contacts[id] = contact;
    _persist();
    notifyListeners();
    return contact;
  }

  void removeContact({
    required String actingUserId,
    required String contactId,
  }) {
    final existing = _contacts[contactId];
    if (existing == null || existing.ownerUserId != actingUserId) {
      throw const OwnershipException('Cannot remove another user contact.');
    }
    _contacts.remove(contactId);
    _persist();
    notifyListeners();
  }
}

class EmergencyContactsScreen extends StatelessWidget {
  const EmergencyContactsScreen({
    super.key,
    required this.authController,
    required this.contactsRepository,
  });

  final AuthController authController;
  final EmergencyContactsRepository contactsRepository;

  Future<void> _addDialog(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final relCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Emergency Contact'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: 'Name',
                controller: nameCtrl,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Name is required.' : null,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Phone number',
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                validator: (v) =>
                    RegExp(r'^[+0-9()\-\s]{7,20}$').hasMatch((v ?? '').trim())
                        ? null
                        : 'Enter a valid phone number.',
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Relationship (optional)',
                controller: relCtrl,
              ),
            ],
          ),
        ),
        actions: [
          AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: 'Save',
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
          ),
        ],
      ),
    );

    if (saved == true) {
      contactsRepository.addContact(
        actingUserId: authController.session!.userId,
        name: nameCtrl.text,
        phoneNumber: phoneCtrl.text,
        relationship: relCtrl.text,
      );
    }

    nameCtrl.dispose();
    phoneCtrl.dispose();
    relCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency Contacts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDialog(context),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Add Contact'),
      ),
      body: ListenableBuilder(
        listenable: contactsRepository,
        builder: (context, _) {
          final contacts = contactsRepository.listForUser(uid);
          if (contacts.isEmpty) {
            return EmptyStateView(
              icon: Icons.contact_phone_outlined,
              title: 'No emergency contacts saved',
              message:
                  'Add trusted contacts manually. Calls are only placed when you tap Call.',
              actionLabel: 'Add Contact',
              onAction: () => _addDialog(context),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            itemCount: contacts.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppTokens.spaceSm),
            itemBuilder: (context, index) {
              final c = contacts[index];
              return AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.contact_phone_outlined),
                    const SizedBox(width: AppTokens.spaceMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            c.relationship.isEmpty
                                ? c.phoneNumber
                                : '${c.phoneNumber} · ${c.relationship}',
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Confirm call to ${c.name}',
                      icon: const Icon(Icons.call_outlined),
                      onPressed: () {
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Call ${c.name}?'),
                            content: Text(
                              'Use your device dialer to call ${c.phoneNumber}. No call is placed automatically.',
                            ),
                            actions: [
                              AppButton(
                                label: 'Close',
                                variant: AppButtonVariant.text,
                                onPressed: () => Navigator.of(ctx).pop(),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Remove contact',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => contactsRepository.removeContact(
                        actingUserId: uid,
                        contactId: c.id,
                      ),
                    ),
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
