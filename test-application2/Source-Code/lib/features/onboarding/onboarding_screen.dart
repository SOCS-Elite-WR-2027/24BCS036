import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import 'onboarding_store.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

/// Concise onboarding explaining BreakdownBuddy's planned roadside categories
/// without requesting permissions or inventing partner availability claims.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onboardingStore,
  });

  final OnboardingStore onboardingStore;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      icon: Icons.build_outlined,
      title: 'Roadside Assistance Categories',
      description:
          'Request support for mechanical issues, towing, emergency fuel delivery, flat tyres, and dead batteries where configured.',
    ),
    _OnboardingSlide(
      icon: Icons.location_on_outlined,
      title: 'Location Only When Needed',
      description:
          'We ask for location permission only when you choose to share your position for an assistance request, with manual fallback.',
    ),
    _OnboardingSlide(
      icon: Icons.health_and_safety_outlined,
      title: 'Safety & Emergency Contacts',
      description:
          'Access cautious first-step roadside guidance and keep your own emergency contacts ready for quick calling.',
    ),
  ];

  int _index = 0;

  Future<void> _finishTo(String route) async {
    await widget.onboardingStore.setCompleted(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slide = _slides[_index];
    final isLast = _index == _slides.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome to BreakdownBuddy'),
        actions: [
          AppButton(
            label: 'Skip',
            variant: AppButtonVariant.text,
            onPressed: () => _finishTo(AppRoutes.login),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              AppCard(
                padding: const EdgeInsets.all(AppTokens.spaceLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      slide.icon,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    Text(
                      slide.title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      slide.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (i) => Container(
                    width: i == _index ? 24 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == _index
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (!isLast)
                AppButton(
                  label: 'Next',
                  expand: true,
                  onPressed: () => setState(() => _index++),
                )
              else ...[
                AppButton(
                  label: 'Create Account',
                  expand: true,
                  onPressed: () => _finishTo(AppRoutes.register),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                AppButton(
                  label: 'Sign In',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () => _finishTo(AppRoutes.login),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
