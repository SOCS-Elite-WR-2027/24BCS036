import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../location/location_models.dart';
import '../services/service_models.dart';
import 'provider_models.dart';

class NearbyProvidersScreen extends StatelessWidget {
  const NearbyProvidersScreen({
    super.key,
    required this.providerRepository,
    required this.selectedService,
    this.driverLocation,
    this.loadError,
    this.onRetry,
    this.onSelectProvider,
  });

  final ProviderRepository providerRepository;
  final ServiceCategoryId selectedService;
  final GeoPoint? driverLocation;
  final String? loadError;
  final VoidCallback? onRetry;
  final ValueChanged<DiscoveredProvider>? onSelectProvider;

  @override
  Widget build(BuildContext context) {
    final category = ServiceCatalog.byId(selectedService);
    return Scaffold(
      appBar: AppBar(title: Text('Providers · ${category.title}')),
      body: loadError != null
          ? ErrorStateView(
              title: 'Could not load providers',
              message: loadError!,
              onRetry: onRetry,
            )
          : ListenableBuilder(
              listenable: providerRepository,
              builder: (context, _) {
                final matches = providerRepository.discover(
                  serviceCategory: selectedService,
                  driverLocation: driverLocation,
                );
                if (matches.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.storefront_outlined,
                    title: 'No eligible providers found',
                    message:
                        'No verified, available providers currently match this service and area. No fake providers are shown.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(AppTokens.spaceMd),
                  itemCount: matches.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTokens.spaceSm),
                  itemBuilder: (context, index) {
                    final item = matches[index];
                    final p = item.provider;
                    return AppCard(
                      onTap: onSelectProvider == null
                          ? null
                          : () => onSelectProvider!(item),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_outlined, size: 28),
                          const SizedBox(width: AppTokens.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.businessName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  item.distanceKm != null
                                      ? '${p.serviceAreaLabel} · ${item.distanceKm!.toStringAsFixed(1)} km away'
                                      : p.serviceAreaLabel,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const StatusBadge(
                            label: 'Verified',
                            tone: StatusTone.success,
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
