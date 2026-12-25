import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../location/location_models.dart';
import '../services/service_models.dart';
import 'booking_models.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    required this.authController,
    required this.bookingRepository,
    this.initialCategory = ServiceCategoryId.mechanic,
  });

  final AuthController authController;
  final BookingRepository bookingRepository;
  final ServiceCategoryId initialCategory;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  late ServiceCategoryId _category = widget.initialCategory;
  String? _error;

  @override
  void dispose() {
    _vehicleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _reviewAndSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cat = ServiceCatalog.byId(_category);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review Assistance Request'),
        content: Text(
          'Service: ${cat.title}\n'
          'Vehicle: ${_vehicleCtrl.text.trim()}\n'
          'Location: ${_locationCtrl.text.trim()}\n'
          '${cat.priceLabel}',
        ),
        actions: [
          AppButton(
            label: 'Back',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: 'Submit Request',
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      widget.bookingRepository.createRequest(
        authenticatedDriverId: widget.authController.session!.userId,
        serviceCategory: _category,
        vehicleLabel: _vehicleCtrl.text,
        problemDescription: _descCtrl.text,
        location: SelectedLocation(
          label: _locationCtrl.text.trim(),
          isManual: true,
        ),
      );
      setState(() => _error = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request submitted — waiting for a provider.'),
          ),
        );
      }
    } on BookingException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request Assistance')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          child: Form(
            key: _formKey,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<ServiceCategoryId>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Service category'),
                    items: ServiceCatalog.categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.title),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Vehicle (e.g. 2022 Toyota Corolla)',
                    controller: _vehicleCtrl,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter your vehicle.' : null,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Location or landmark',
                    controller: _locationCtrl,
                    validator: (v) =>
                        (v ?? '').trim().length < 3 ? 'Enter location.' : null,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppTextField(
                    label: 'Problem description',
                    controller: _descCtrl,
                    maxLines: 3,
                    validator: (v) => (v ?? '').trim().length < 5
                        ? 'Describe the issue.'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: AppTokens.spaceLg),
                  AppButton(
                    label: 'Review & Submit',
                    expand: true,
                    onPressed: _reviewAndSubmit,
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

class DriverRequestsScreen extends StatelessWidget {
  const DriverRequestsScreen({
    super.key,
    required this.authController,
    required this.bookingRepository,
  });

  final AuthController authController;
  final BookingRepository bookingRepository;

  @override
  Widget build(BuildContext context) {
    final uid = authController.session!.userId;
    return Scaffold(
      appBar: AppBar(title: const Text('Assistance Requests')),
      body: ListenableBuilder(
        listenable: bookingRepository,
        builder: (context, _) {
          final requests = bookingRepository.listForDriver(uid);
          if (requests.isEmpty) {
            return const EmptyStateView(
              icon: Icons.history,
              title: 'No assistance requests yet',
              message: 'Submitted roadside requests and statuses will appear here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            itemCount: requests.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppTokens.spaceSm),
            itemBuilder: (context, index) {
              final r = requests[index];
              final cat = ServiceCatalog.byId(r.serviceCategory);
              return AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${cat.title} (${r.id})',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        StatusBadge(
                          label: r.status.name.toUpperCase(),
                          tone: r.status == RequestStatus.completed
                              ? StatusTone.success
                              : r.status == RequestStatus.cancelled
                                  ? StatusTone.danger
                                  : StatusTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    Text('${r.vehicleLabel} · ${r.location.label}'),
                    Text(r.problemDescription),
                    if (r.isActive) ...[
                      const SizedBox(height: AppTokens.spaceSm),
                      AppButton(
                        label: 'Cancel Request',
                        variant: AppButtonVariant.text,
                        onPressed: () => bookingRepository.transitionStatus(
                          requestId: r.id,
                          actorUserId: uid,
                          nextStatus: RequestStatus.cancelled,
                        ),
                      ),
                    ],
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
