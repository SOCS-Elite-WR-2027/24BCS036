import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../location/location_models.dart';
import '../location/map_links.dart';
import '../notifications/notification_service.dart';
import '../providers/provider_models.dart';
import '../services/service_models.dart';
import 'booking_models.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    required this.authController,
    required this.bookingRepository,
    this.providerRepository,
    this.notificationService,
    this.initialCategory = ServiceCategoryId.mechanic,
    this.initialLocation,
  });

  final AuthController authController;
  final BookingRepository bookingRepository;
  final ProviderRepository? providerRepository;
  final NotificationService? notificationService;
  final ServiceCategoryId initialCategory;
  final SelectedLocation? initialLocation;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  late final TextEditingController _locationCtrl =
      TextEditingController(text: widget.initialLocation?.label ?? '');
  late ServiceCategoryId _category = widget.initialCategory;
  String? _error;

  @override
  void dispose() {
    _vehicleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  List<DiscoveredProvider> _eligibleRecipients() {
    final repo = widget.providerRepository;
    if (repo == null) return const [];
    return repo.discover(
      serviceCategory: _category,
      driverLocation: widget.initialLocation?.coordinates,
    );
  }

  Future<void> _reviewAndSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cat = ServiceCatalog.byId(_category);
    final recipients = _eligibleRecipients();
    final recipientSummary = recipients.isEmpty
        ? 'No verified providers currently online — request will stay pending.'
        : 'Eligible providers notified: ${recipients.map((r) => r.provider.businessName).join(', ')}';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review Assistance Request'),
        content: Text(
          'Service: ${cat.title}\n'
          'Vehicle: ${_vehicleCtrl.text.trim()}\n'
          'Location: ${_locationCtrl.text.trim()}\n'
          '${cat.priceLabel}\n\n'
          '$recipientSummary',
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
      final uid = widget.authController.session!.userId;
      final req = widget.bookingRepository.createRequest(
        authenticatedDriverId: uid,
        driverName: widget.authController.session!.fullName,
        serviceCategory: _category,
        vehicleLabel: _vehicleCtrl.text,
        problemDescription: _descCtrl.text,
        location: SelectedLocation(
          label: _locationCtrl.text.trim(),
          coordinates: widget.initialLocation?.coordinates,
          isManual: widget.initialLocation?.isManual ?? true,
        ),
      );
      widget.notificationService?.emit(
        recipientUserId: uid,
        requestId: req.id,
        eventType: NotificationEventType.requestReceived,
      );
      for (final r in recipients) {
        widget.notificationService?.emit(
          recipientUserId: r.provider.ownerUserId,
          requestId: req.id,
          eventType: NotificationEventType.requestReceived,
          customDedupeSuffix: 'provider_${r.provider.id}',
        );
      }
      setState(() => _error = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Request ${req.id} submitted — waiting for a provider.',
            ),
          ),
        );
      }
    } on BookingException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipients = _eligibleRecipients();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Request Assistance')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Who will receive this request',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppTokens.spaceXs),
                          if (recipients.isEmpty)
                            const Text(
                              'No verified, available providers match this category right now. Your request will wait in the open queue for verified providers.',
                            )
                          else
                            Wrap(
                              spacing: AppTokens.spaceSm,
                              runSpacing: AppTokens.spaceXs,
                              children: recipients
                                  .map(
                                    (r) => StatusBadge(
                                      label: r.distanceKm != null
                                          ? '${r.provider.businessName} (${r.distanceKm!.toStringAsFixed(1)} km)'
                                          : r.provider.businessName,
                                      tone: StatusTone.success,
                                      icon: Icons.verified_outlined,
                                    ),
                                  )
                                  .toList(),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<ServiceCategoryId>(
                            initialValue: _category,
                            decoration: const InputDecoration(
                              labelText: 'Service category',
                            ),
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
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? 'Enter your vehicle.'
                                : null,
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          AppTextField(
                            label: 'Location or landmark',
                            controller: _locationCtrl,
                            validator: (v) => (v ?? '').trim().length < 3
                                ? 'Enter location.'
                                : null,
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
                              style: TextStyle(color: theme.colorScheme.error),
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
                  ],
                ),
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
              message:
                  'Submitted roadside requests and statuses will appear here.',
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
                    if (r.assignedProviderId != null)
                      Text(
                        'Assigned Provider: ${r.assignedProviderId}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Wrap(
                      spacing: AppTokens.spaceSm,
                      children: [
                        AppButton(
                          label: 'View in Google Maps',
                          icon: Icons.open_in_new,
                          variant: AppButtonVariant.text,
                          onPressed: () => MapLinks.openExternal(
                            MapLinks.googleMapsSearchUri(
                              query: r.location.label,
                              coordinates: r.location.coordinates,
                            ),
                          ),
                        ),
                        if (r.isActive)
                          AppButton(
                            label: 'Track Live',
                            icon: Icons.my_location,
                            variant: AppButtonVariant.text,
                            onPressed: () => Navigator.of(context)
                                .pushNamed(AppRoutes.driverTracking),
                          ),
                        if (r.isActive)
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
