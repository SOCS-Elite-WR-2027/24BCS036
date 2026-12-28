import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import 'driver_models.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({
    super.key,
    required this.authController,
    required this.driverRepository,
  });

  final AuthController authController;
  final DriverRepository driverRepository;

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final session = widget.authController.session!;
    final profile = widget.driverRepository.getProfile(
      actingUserId: session.userId,
      fallbackName: session.fullName,
      fallbackEmail: session.email,
    );
    _nameController = TextEditingController(text: profile.fullName);
    _phoneController = TextEditingController(text: profile.phone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = widget.authController.session!;
    widget.driverRepository.updateProfile(
      actingUserId: session.userId,
      targetUserId: session.userId,
      fullName: _nameController.text,
      phone: _phoneController.text,
    );
    setState(() => _statusMessage = 'Profile updated.');
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.authController.session!;
    return Scaffold(
      appBar: AppBar(title: const Text('Driver Profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Form(
            key: _formKey,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    session.email,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Full name',
                    controller: _nameController,
                    prefixIcon: Icons.person_outline,
                    validator: AuthController.validateName,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Phone number (optional)',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_outlined,
                    validator: DriverRepository.validatePhone,
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    StatusBadge(
                      label: _statusMessage!,
                      tone: StatusTone.success,
                      icon: Icons.check_circle_outline,
                    ),
                  ],
                  const SizedBox(height: AppTokens.spaceLg),
                  AppButton(
                    label: 'Save Profile',
                    expand: true,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DriverVehiclesScreen extends StatelessWidget {
  const DriverVehiclesScreen({
    super.key,
    required this.authController,
    required this.driverRepository,
  });

  final AuthController authController;
  final DriverRepository driverRepository;

  Future<void> _showVehicleDialog(
    BuildContext context, {
    Vehicle? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final makeCtrl = TextEditingController(text: existing?.make ?? '');
    final modelCtrl = TextEditingController(text: existing?.model ?? '');
    final yearCtrl = TextEditingController(
      text: existing != null ? '${existing.year}' : '',
    );
    final plateCtrl = TextEditingController(text: existing?.plateNumber ?? '');
    final colorCtrl = TextEditingController(text: existing?.color ?? '');
    final fuelCtrl = TextEditingController(text: existing?.fuelType ?? 'Petrol');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Vehicle' : 'Edit Vehicle'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  label: 'Make',
                  controller: makeCtrl,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Make is required.' : null,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppTextField(
                  label: 'Model',
                  controller: modelCtrl,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Model is required.' : null,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppTextField(
                  label: 'Year',
                  controller: yearCtrl,
                  keyboardType: TextInputType.number,
                  validator: DriverRepository.validateYear,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppTextField(
                  label: 'Plate number',
                  controller: plateCtrl,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Plate is required.' : null,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppTextField(
                  label: 'Fuel type (e.g. Petrol, Diesel, EV)',
                  controller: fuelCtrl,
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppTextField(
                  label: 'Color (optional)',
                  controller: colorCtrl,
                ),
              ],
            ),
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
      final uid = authController.session!.userId;
      if (existing == null) {
        driverRepository.addVehicle(
          actingUserId: uid,
          make: makeCtrl.text,
          model: modelCtrl.text,
          year: int.parse(yearCtrl.text.trim()),
          plateNumber: plateCtrl.text,
          color: colorCtrl.text,
          fuelType: fuelCtrl.text,
        );
      } else {
        driverRepository.updateVehicle(
          actingUserId: uid,
          updated: existing.copyWith(
            make: makeCtrl.text.trim(),
            model: modelCtrl.text.trim(),
            year: int.parse(yearCtrl.text.trim()),
            plateNumber: plateCtrl.text,
            color: colorCtrl.text.trim(),
            fuelType: fuelCtrl.text.trim(),
          ),
        );
      }
    }

    makeCtrl.dispose();
    modelCtrl.dispose();
    yearCtrl.dispose();
    plateCtrl.dispose();
    colorCtrl.dispose();
    fuelCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    return Scaffold(
      appBar: AppBar(title: const Text('My Vehicles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showVehicleDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Vehicle'),
      ),
      body: ListenableBuilder(
        listenable: driverRepository,
        builder: (context, _) {
          final vehicles = driverRepository.listVehicles(uid);
          if (vehicles.isEmpty) {
            return EmptyStateView(
              icon: Icons.directions_car_outlined,
              title: 'No vehicles yet',
              message: 'Add your vehicle so providers can assist you faster.',
              actionLabel: 'Add Vehicle',
              onAction: () => _showVehicleDialog(context),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            itemCount: vehicles.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppTokens.spaceSm),
            itemBuilder: (context, index) {
              final v = vehicles[index];
              return AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.directions_car_outlined, size: 32),
                    const SizedBox(width: AppTokens.spaceMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${v.displayName}${v.isDefault ? ' (Default)' : ''}',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            v.color.isEmpty
                                ? '${v.plateNumber} · ${v.fuelType}'
                                : '${v.plateNumber} · ${v.fuelType} · ${v.color}',
                          ),
                        ],
                      ),
                    ),
                    if (!v.isDefault)
                      IconButton(
                        tooltip: 'Set as default vehicle',
                        icon: const Icon(Icons.star_outline),
                        onPressed: () => driverRepository.setDefaultVehicle(
                          actingUserId: uid,
                          vehicleId: v.id,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Edit vehicle',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () =>
                          _showVehicleDialog(context, existing: v),
                    ),
                    IconButton(
                      tooltip: 'Remove vehicle',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => driverRepository.removeVehicle(
                        actingUserId: uid,
                        vehicleId: v.id,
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
