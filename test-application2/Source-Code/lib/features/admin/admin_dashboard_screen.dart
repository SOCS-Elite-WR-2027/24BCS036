import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../providers/provider_models.dart';

/// Administrator console for verifying or suspending service providers.
/// Enforces `UserRole.admin` before rendering or mutating state.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({
    super.key,
    required this.authController,
    required this.providerRepository,
  });

  final AuthController authController;
  final ProviderRepository providerRepository;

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
            listenable: providerRepository,
            builder: (context, _) {
              final providers = providerRepository.allProviders;
              if (providers.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'No providers registered',
                  message:
                      'Providers who register will appear here for verification.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                itemCount: providers.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTokens.spaceSm),
                itemBuilder: (context, index) {
                  final p = providers[index];
                  return AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                p.businessName,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            StatusBadge(
                              label: p.verificationStatus.name.toUpperCase(),
                              tone: p.verificationStatus ==
                                      ProviderVerificationStatus.verified
                                  ? StatusTone.success
                                  : p.verificationStatus ==
                                          ProviderVerificationStatus.suspended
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
                                label: 'Verify',
                                onPressed: () =>
                                    providerRepository.setVerificationStatus(
                                  isAdmin: true,
                                  providerId: p.id,
                                  status: ProviderVerificationStatus.verified,
                                ),
                              ),
                            if (p.verificationStatus !=
                                ProviderVerificationStatus.suspended)
                              AppButton(
                                label: 'Suspend',
                                variant: AppButtonVariant.danger,
                                onPressed: () =>
                                    providerRepository.setVerificationStatus(
                                  isAdmin: true,
                                  providerId: p.id,
                                  status: ProviderVerificationStatus.suspended,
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
        ),
      ),
    );
  }
}
