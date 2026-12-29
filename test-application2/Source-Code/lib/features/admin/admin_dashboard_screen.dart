import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../booking/booking_models.dart';
import '../providers/provider_models.dart';
import '../services/service_models.dart';

/// Administrator console for Provider Management, Provider Verification,
/// and request monitoring. Strictly enforces `UserRole.admin`.
class AdminDashboardScreen extends StatefulWidget {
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
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  ProviderVerificationStatus? _filterStatus;
  bool _isRefreshing = false;
  String? _busyProviderId;

  @override
  void initState() {
    super.initState();
    if (widget.authController.session?.role == UserRole.admin &&
        widget.providerRepository.hasRemoteApi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    try {
      await widget.providerRepository.refresh();
      await widget.bookingRepository?.refresh();
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _setStatus(
    ProviderProfile provider,
    ProviderVerificationStatus status,
  ) async {
    setState(() => _busyProviderId = provider.id);
    try {
      await widget.providerRepository.setVerificationStatusRemote(
        isAdmin: widget.authController.session?.role == UserRole.admin,
        providerId: provider.id,
        status: status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${provider.businessName} marked as ${status.name.toUpperCase()}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyProviderId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.authController.session;
    final isAdmin = session != null &&
        !session.isExpired() &&
        session.role == UserRole.admin;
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

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.admin_panel_settings_outlined, size: 22),
            SizedBox(width: AppTokens.spaceSm),
            Text('Admin Console'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh providers',
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _refresh,
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await widget.authController.logout();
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
            listenable: widget.bookingRepository == null
                ? widget.providerRepository
                : Listenable.merge([
                    widget.providerRepository,
                    widget.bookingRepository!,
                  ]),
            builder: (context, _) {
              final providers = widget.providerRepository.allProviders;
              final pendingCount = providers
                  .where((p) =>
                      p.verificationStatus ==
                      ProviderVerificationStatus.pending)
                  .length;
              final verifiedCount = providers
                  .where((p) =>
                      p.verificationStatus ==
                      ProviderVerificationStatus.verified)
                  .length;
              final requests =
                  widget.bookingRepository?.allRequests ?? const [];
              final activeCount = requests.where((r) => r.isActive).length;
              final completedCount = requests
                  .where((r) => r.status == RequestStatus.completed)
                  .length;

              final filtered = _filterStatus == null
                  ? providers
                  : providers
                      .where((p) => p.verificationStatus == _filterStatus)
                      .toList(growable: false);

              return ListView(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Signed in as ${session.fullName} (${session.email})',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        Wrap(
                          spacing: AppTokens.spaceSm,
                          runSpacing: AppTokens.spaceSm,
                          children: [
                            StatusBadge(
                              label: 'Mechanics: ${providers.length}',
                              tone: StatusTone.info,
                            ),
                            StatusBadge(
                              label: 'Pending: $pendingCount',
                              tone: StatusTone.warning,
                            ),
                            StatusBadge(
                              label: 'Verified: $verifiedCount',
                              tone: StatusTone.success,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    'Provider Management & Verification',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Wrap(
                    spacing: AppTokens.spaceXs,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      ChoiceChip(
                        label: Text('All (${providers.length})'),
                        selected: _filterStatus == null,
                        onSelected: (_) =>
                            setState(() => _filterStatus = null),
                      ),
                      for (final st in ProviderVerificationStatus.values)
                        ChoiceChip(
                          label: Text(
                            '${st.name[0].toUpperCase()}${st.name.substring(1)} (${providers.where((p) => p.verificationStatus == st).length})',
                          ),
                          selected: _filterStatus == st,
                          onSelected: (_) =>
                              setState(() => _filterStatus = st),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  if (filtered.isEmpty)
                    AppCard(
                      child: Text(
                        providers.isEmpty
                            ? 'No mechanics registered yet. Registered mechanics appear here for verification.'
                            : 'No mechanics match the selected verification filter.',
                      ),
                    )
                  else
                    ...filtered.map(
                      (p) => Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppTokens.spaceSm),
                        child: _ProviderAdminCard(
                          provider: p,
                          isBusy: _busyProviderId == p.id,
                          onApprove: () => _setStatus(
                            p,
                            ProviderVerificationStatus.verified,
                          ),
                          onReject: () => _setStatus(
                            p,
                            ProviderVerificationStatus.rejected,
                          ),
                          onSuspend: () => _setStatus(
                            p,
                            ProviderVerificationStatus.suspended,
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

class _ProviderAdminCard extends StatelessWidget {
  const _ProviderAdminCard({
    required this.provider,
    required this.isBusy,
    required this.onApprove,
    required this.onReject,
    required this.onSuspend,
  });

  final ProviderProfile provider;
  final bool isBusy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onSuspend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusTone = switch (provider.verificationStatus) {
      ProviderVerificationStatus.verified => StatusTone.success,
      ProviderVerificationStatus.pending => StatusTone.warning,
      ProviderVerificationStatus.rejected ||
      ProviderVerificationStatus.suspended =>
        StatusTone.danger,
    };
    final serviceLabels = provider.supportedServices
        .map((s) => ServiceCatalog.byId(s).title)
        .join(', ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  provider.businessName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              StatusBadge(
                label: provider.verificationStatus.name.toUpperCase(),
                tone: statusTone,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceXs),
          if (provider.ownerName != null || provider.ownerEmail != null)
            Text(
              'Owner: ${provider.ownerName ?? 'Mechanic'}'
              '${provider.ownerEmail != null ? ' (${provider.ownerEmail})' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Text(
            '${provider.serviceAreaLabel} · ${provider.contactPhone} · Radius ${provider.coverageRadiusKm.toStringAsFixed(0)} km',
          ),
          const SizedBox(height: AppTokens.spaceXs),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceXs,
            children: [
              StatusBadge(
                label: provider.isAvailable ? 'Online' : 'Offline',
                tone: provider.isAvailable
                    ? StatusTone.success
                    : StatusTone.neutral,
              ),
              if (serviceLabels.isNotEmpty)
                Text(
                  'Services: $serviceLabels',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceXs,
            children: [
              if (provider.verificationStatus !=
                  ProviderVerificationStatus.verified)
                AppButton(
                  label: 'Approve',
                  isLoading: isBusy,
                  onPressed: isBusy ? null : onApprove,
                ),
              if (provider.verificationStatus ==
                  ProviderVerificationStatus.pending)
                AppButton(
                  label: 'Reject',
                  variant: AppButtonVariant.secondary,
                  onPressed: isBusy ? null : onReject,
                ),
              if (provider.verificationStatus !=
                  ProviderVerificationStatus.suspended)
                AppButton(
                  label: 'Suspend',
                  variant: AppButtonVariant.danger,
                  onPressed: isBusy ? null : onSuspend,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
