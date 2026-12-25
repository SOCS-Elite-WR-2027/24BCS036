import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'core/widgets/app_button.dart';
import 'core/widgets/app_card.dart';
import 'core/widgets/state_views.dart';

void main() {
  runApp(const BreakdownBuddyApp());
}

class BreakdownBuddyApp extends StatelessWidget {
  const BreakdownBuddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BreakdownBuddy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const _DesignSystemPlaceholderHome(),
    );
  }
}

class _DesignSystemPlaceholderHome extends StatelessWidget {
  const _DesignSystemPlaceholderHome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('BreakdownBuddy')),
      body: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StatusBadge(
                    label: 'Design System Ready',
                    tone: StatusTone.info,
                    icon: Icons.palette_outlined,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(
                    'Roadside assistance baseline initialized.',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppTokens.spaceXs),
                  Text(
                    'Navigation and feature workflows will be wired in upcoming phases.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppButton(
                    label: 'Primary Action',
                    icon: Icons.build_outlined,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
