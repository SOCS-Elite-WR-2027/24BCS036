import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../services/service_models.dart';
import 'provider_models.dart';

class ProviderProfileScreen extends StatefulWidget {
  const ProviderProfileScreen({
    super.key,
    required this.authController,
    required this.providerRepository,
  });

  final AuthController authController;
  final ProviderRepository providerRepository;

  @override
  State<ProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ProviderProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _radiusCtrl = TextEditingController(text: '15');
  final Set<ServiceCategoryId> _selectedServices = {ServiceCategoryId.mechanic};
  ProviderProfile? _existing;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final uid = widget.authController.session?.userId;
    if (uid != null) {
      final matches = widget.providerRepository.allProviders
          .where((p) => p.ownerUserId == uid);
      if (matches.isNotEmpty) {
        final p = matches.first;
        _existing = p;
        _businessCtrl.text = p.businessName;
        _phoneCtrl.text = p.contactPhone;
        _areaCtrl.text = p.serviceAreaLabel;
        _radiusCtrl.text = p.coverageRadiusKm.toStringAsFixed(0);
        _selectedServices
          ..clear()
          ..addAll(p.supportedServices);
      }
    }
  }

  @override
  void dispose() {
    _businessCtrl.dispose();
    _phoneCtrl.dispose();
    _areaCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedServices.isEmpty) {
      setState(() => _statusMessage = 'Select at least one service category.');
      return;
    }
    final uid = widget.authController.session!.userId;
    final radius = double.parse(_radiusCtrl.text.trim());
    if (_existing == null) {
      _existing = widget.providerRepository.registerProvider(
        actingUserId: uid,
        businessName: _businessCtrl.text,
        contactPhone: _phoneCtrl.text,
        supportedServices: Set.from(_selectedServices),
        serviceAreaLabel: _areaCtrl.text,
        coverageRadiusKm: radius,
      );
      setState(() => _statusMessage = 'Registered — awaiting admin verification.');
    } else {
      widget.providerRepository.updateOwnProfile(
        actingUserId: uid,
        providerId: _existing!.id,
        businessName: _businessCtrl.text,
        contactPhone: _phoneCtrl.text,
        supportedServices: Set.from(_selectedServices),
        serviceAreaLabel: _areaCtrl.text,
        coverageRadiusKm: radius,
      );
      setState(() => _statusMessage = 'Provider profile updated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _existing?.verificationStatus ?? ProviderVerificationStatus.pending;
    return Scaffold(
      appBar: AppBar(title: const Text('Provider Profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Form(
            key: _formKey,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatusBadge(
                    label: 'Verification: ${status.name.toUpperCase()}',
                    tone: status == ProviderVerificationStatus.verified
                        ? StatusTone.success
                        : status == ProviderVerificationStatus.suspended
                            ? StatusTone.danger
                            : StatusTone.warning,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Business name',
                    controller: _businessCtrl,
                    validator: (v) =>
                        (v ?? '').trim().length < 2 ? 'Enter business name.' : null,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  AppTextField(
                    label: 'Contact phone',
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        (v ?? '').trim().length < 7 ? 'Enter contact phone.' : null,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  AppTextField(
                    label: 'Service area',
                    controller: _areaCtrl,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter service area.' : null,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  AppTextField(
                    label: 'Coverage radius (km)',
                    controller: _radiusCtrl,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final r = double.tryParse((v ?? '').trim());
                      if (r == null || r <= 0 || r > 200) {
                        return 'Enter radius between 1 and 200 km.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  const Text('Supported services'),
                  const SizedBox(height: AppTokens.spaceXs),
                  Wrap(
                    spacing: AppTokens.spaceSm,
                    runSpacing: AppTokens.spaceXs,
                    children: ServiceCatalog.categories.map((cat) {
                      final selected = _selectedServices.contains(cat.id);
                      return FilterChip(
                        label: Text(cat.title),
                        selected: selected,
                        onSelected: (value) {
                          setState(() {
                            if (value) {
                              _selectedServices.add(cat.id);
                            } else {
                              _selectedServices.remove(cat.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(_statusMessage!),
                  ],
                  const SizedBox(height: AppTokens.spaceLg),
                  AppButton(
                    label: _existing == null ? 'Register Provider' : 'Save Profile',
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
