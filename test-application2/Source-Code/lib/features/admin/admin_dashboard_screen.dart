import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../booking/booking_models.dart';
import '../providers/provider_models.dart';

/// Administrator console for verifying/suspending providers and monitoring
/// active & completed requests. Enforces `UserRole.admin`.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({
    super.key,
    required this.authController,
    required this.providerRepository,
    this.bookingRepository,
  });

  final AuthController authController;
  final ProviderRepository providerRepository;
  final BookingRepository? bookingRepository;

  @override
  Widget build(BuildContext context) {
    final isAdmin = authController.session?.role == UserRole.admin;
    if (!isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Console')),
        body: ErrorStateView(
          title: 'Administrator access required',
          message: 'Only administrators can verify or suspend providers.',
          onRetry: () => Navigator.of(context).maybePop(),
          retryLabel: 'Go back',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Console'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authController.logout();
              if (!context.mounted) return;
              Navigator.of(context)
                  .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
          child: ListenableBuilder(
            listenable: bookingRepository == null
                ? providerRepository
                : Listenable.merge([providerRepository, bookingRepository!]),
            builder: (context, _) {
              final providers = providerRepository.allProviders;
              final requests = bookingRepository?.allRequests ?? const [];
              final activeCount = requests.where((r) => r.isActive).length;
              final completedCount = requests
                  .where((r) => r.status == RequestStatus.completed)
                  .length;

              return ListView(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                children: [
                  AppCard(
                    child: Wrap(
                      spacing: AppTokens.spaceMd,
                      runSpacing: AppTokens.spaceSm,
                      children: [
                        StatusBadge(
                          label: 'Providers: ${providers.length}',
                          tone: StatusTone.info,
                        ),
                        StatusBadge(
                          label: 'Active Requests: $activeCount',
                          tone: StatusTone.warning,
                        ),
                        StatusBadge(
                          label: 'Completed: $completedCount',
                          tone: StatusTone.success,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Provider Verification',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  if (providers.isEmpty)
                    const AppCard(
                      child: Text(
                        'No providers registered yet. Registered providers appear here for verification.',
                      ),
                    )
                  else
                    ...providers.map(
                      (p) => Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppTokens.spaceSm),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.businessName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  StatusBadge(
                                    label:
                                        p.verificationStatus.name.toUpperCase(),
                                    tone: p.verificationStatus ==
                                            ProviderVerificationStatus.verified
                                        ? StatusTone.success
                                        : (p.verificationStatus ==
                                                    ProviderVerificationStatus
                                                        .suspended ||
                                                p.verificationStatus ==
                                                    ProviderVerificationStatus
                                                        .rejected)
                                            ? StatusTone.danger
                                            : StatusTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppTokens.spaceXs),
                              Text(
                                '${p.serviceAreaLabel} · ${p.contactPhone} · Radius ${p.coverageRadiusKm.toStringAsFixed(0)} km',
                              ),
                              const SizedBox(height: AppTokens.spaceSm),
                              Wrap(
                                spacing: AppTokens.spaceSm,
                                children: [
                                  if (p.verificationStatus !=
                                      ProviderVerificationStatus.verified)
                                    AppButton(
                                      label: 'Approve',
                                      onPressed: () => providerRepository
                                          .setVerificationStatus(
                                        isAdmin: true,
                                        providerId: p.id,
                                        status:
                                            ProviderVerificationStatus.verified,
                                      ),
                                    ),
                                  if (p.verificationStatus ==
                                      ProviderVerificationStatus.pending)
                                    AppButton(
                                      label: 'Reject',
                                      variant: AppButtonVariant.secondary,
                                      onPressed: () => providerRepository
                                          .setVerificationStatus(
                                        isAdmin: true,
                                        providerId: p.id,
                                        status:
                                            ProviderVerificationStatus.rejected,
                                      ),
                                    ),
                                  if (p.verificationStatus !=
                                      ProviderVerificationStatus.suspended)
                                    AppButton(
                                      label: 'Suspend',
                                      variant: AppButtonVariant.danger,
                                      onPressed: () => providerRepository
                                          .setVerificationStatus(
                                        isAdmin: true,
                                        providerId: p.id,
                                        status: ProviderVerificationStatus
                                            .suspended,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
