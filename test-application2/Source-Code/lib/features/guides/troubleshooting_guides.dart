import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';

class TroubleshootingGuide {
  const TroubleshootingGuide({
    required this.id,
    required this.title,
    required this.icon,
    required this.safeFirstSteps,
    required this.doNotAttempt,
    required this.escalateWhen,
  });

  final String id;
  final String title;
  final IconData icon;
  final List<String> safeFirstSteps;
  final List<String> doNotAttempt;
  final String escalateWhen;
}

/// Offline, safety-first roadside guides. Avoids risky repair procedures.
abstract final class TroubleshootingCatalog {
  static const List<TroubleshootingGuide> guides = [
    TroubleshootingGuide(
      id: 'flat_tyre',
      title: 'Flat Tyre',
      icon: Icons.tire_repair_outlined,
      safeFirstSteps: [
        'Slow down gently and move to a flat, well-lit area away from traffic if safe to do so.',
        'Turn on hazard warning lights and engage the parking brake.',
        'Keep passengers safely away from the roadway.',
      ],
      doNotAttempt: [
        'Do not change a tyre on a narrow shoulder, slope, or active traffic lane.',
        'Do not work under a vehicle supported only by a jack.',
      ],
      escalateWhen:
          'Request flat-tyre or towing assistance whenever the location is uneven, dark, or close to traffic.',
    ),
    TroubleshootingGuide(
      id: 'battery',
      title: 'Dead Battery',
      icon: Icons.battery_alert_outlined,
      safeFirstSteps: [
        'Move out of traffic if possible and switch on hazard warning lights.',
        'Turn off headlights, air conditioning, and accessories to conserve remaining charge.',
        'Wait inside the vehicle with doors locked only if it is unsafe outside; otherwise stay well off the road.',
      ],
      doNotAttempt: [
        'Do not touch corroded, leaking, or damaged battery terminals.',
        'Do not attempt electrical wiring or jump-start repairs if you see smoke or smell sulfur.',
      ],
      escalateWhen:
          'Request battery assistance or a qualified mechanic if the battery is swollen, cracked, or repeatedly fails.',
    ),
    TroubleshootingGuide(
      id: 'overheating',
      title: 'Overheating Warning',
      icon: Icons.thermostat_outlined,
      safeFirstSteps: [
        'Pull over safely as soon as possible and switch off the engine.',
        'Turn on hazard warning lights and let the engine cool completely.',
        'Move away from the hood if steam or smoke is visible.',
      ],
      doNotAttempt: [
        'Never open the radiator cap or coolant reservoir while the engine is hot — scalding steam can cause severe burns.',
        'Do not continue driving with a red temperature warning light.',
      ],
      escalateWhen:
          'Request towing or mechanic assistance immediately if you see steam, leaks, or persistent warning lights.',
    ),
    TroubleshootingGuide(
      id: 'fuel_shortage',
      title: 'Fuel Shortage',
      icon: Icons.local_gas_station_outlined,
      safeFirstSteps: [
        'Coast safely onto a wide shoulder or parking area away from traffic.',
        'Turn on hazard warning lights and engage the parking brake.',
        'Note your nearest landmark or highway marker before requesting help.',
      ],
      doNotAttempt: [
        'Do not walk along busy highways to fetch fuel.',
        'Do not smoke or use open flames near the vehicle.',
      ],
      escalateWhen:
          'Request emergency fuel delivery or towing to the nearest fuel station.',
    ),
  ];
}

class TroubleshootingGuidesScreen extends StatelessWidget {
  const TroubleshootingGuidesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Safety & Troubleshooting Guides')),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        children: [
          const StatusBadge(
            label: 'Available offline · Safety-first guidance only',
            tone: StatusTone.info,
            icon: Icons.shield_outlined,
          ),
          const SizedBox(height: AppTokens.spaceMd),
          ...TroubleshootingCatalog.guides.map(
            (g) => Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(g.icon, color: theme.colorScheme.primary),
                        const SizedBox(width: AppTokens.spaceSm),
                        Text(
                          g.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      'Safe First Steps',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    ...g.safeFirstSteps.map((s) => Text('• $s')),
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      'Do Not Attempt',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.error,
                      ),
                    ),
                    ...g.doNotAttempt.map((s) => Text('• $s')),
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      'When to Call Help: ${g.escalateWhen}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
