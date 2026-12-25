import 'package:breakdown_buddy/features/guides/troubleshooting_guides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('all safety-first roadside guides render warnings', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: TroubleshootingGuidesScreen()),
    );

    expect(find.text('Flat Tyre'), findsOneWidget);
    expect(find.text('Dead Battery'), findsOneWidget);
    expect(find.text('Do Not Attempt'), findsWidgets);
    expect(
      find.textContaining('Safety-first guidance only'),
      findsOneWidget,
    );
  });
}
