import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import 'pricing_calculator.dart';
import 'service_models.dart';

class ServiceDetailsScreen extends StatelessWidget {
  const ServiceDetailsScreen({
    super.key,
    required this.category,
    this.distanceKm,
    this.onProceedToBooking,
  });

  final AssistanceCategory category;
  final double? distanceKm;
  final VoidCallback? onProceedToBooking;

  @override
  Widget build(BuildContext context) {
    final estimate = PricingCalculator.estimate(
      category: category,
      distanceKm: distanceKm,
    );
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(category.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(category.icon, size: 32, color: theme.colorScheme.primary),
                      const SizedBox(width: AppTokens.spaceMd),
                      Expanded(
                        child: Text(
                          category.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(category.shortDescription),
                  const SizedBox(height: AppTokens.spaceMd),
                  StatusBadge(
                    label: estimate.isFixedPrice ? 'Fixed Price' : 'Quote Required',
                    tone: estimate.isFixedPrice
                        ? StatusTone.success
                        : StatusTone.warning,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(
                    estimate.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (estimate.distanceFee > 0)
                    Text(
                      'Base: ${estimate.currency} ${estimate.baseFee.toStringAsFixed(2)} · Extra distance: ${estimate.currency} ${estimate.distanceFee.toStringAsFixed(2)}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Included', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppTokens.spaceXs),
                  ...category.inclusions.map((i) => Text('• $i')),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text('Not Included', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppTokens.spaceXs),
                  ...category.exclusions.map((e) => Text('• $e')),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceLg),
            if (onProceedToBooking != null)
              AppButton(
                label: 'Continue to Request',
                expand: true,
                onPressed: onProceedToBooking,
              ),
          ],
        ),
      ),
    );
  }
}
