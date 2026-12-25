import 'package:breakdown_buddy/core/theme/app_theme.dart';
import 'package:breakdown_buddy/core/theme/app_tokens.dart';
import 'package:breakdown_buddy/core/widgets/app_button.dart';
import 'package:breakdown_buddy/core/widgets/app_card.dart';
import 'package:breakdown_buddy/core/widgets/state_views.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppTheme light and dark use Material 3', (tester) async {
    expect(AppTheme.light().useMaterial3, isTrue);
    expect(AppTheme.dark().useMaterial3, isTrue);
    expect(AppTheme.light().brightness, Brightness.light);
    expect(AppTheme.dark().brightness, Brightness.dark);
  });

  testWidgets('AppButton triggers callback and blocks tap when loading',
      (tester) async {
    var tapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              AppButton(label: 'Request Help', onPressed: () => tapped++),
              AppButton(
                label: 'Submitting',
                isLoading: true,
                onPressed: () => tapped++,
              ),
            ],
          ),
        ),
      ),
    );

    final size = tester.getSize(find.widgetWithText(FilledButton, 'Request Help'));
    expect(size.height, greaterThanOrEqualTo(AppTokens.minTouchTarget));

    await tester.tap(find.text('Request Help'));
    expect(tapped, 1);

    await tester.tap(find.text('Submitting'));
    expect(tapped, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('EmptyStateView, ErrorStateView, StatusBadge, and AppCard render',
      (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const AppCard(
                  child: StatusBadge(label: 'Pending', tone: StatusTone.warning),
                ),
                const EmptyStateView(
                  icon: Icons.directions_car_outlined,
                  title: 'No vehicles',
                  message: 'Add a vehicle to request roadside help.',
                ),
                ErrorStateView(
                  title: 'Network error',
                  message: 'Could not reach service.',
                  onRetry: () => retried = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('No vehicles'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
