import 'package:breakdown_buddy/features/location/location_models.dart';
import 'package:breakdown_buddy/features/location/map_links.dart';
import 'package:breakdown_buddy/features/safety/sos_toolkit_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('MapLinks builds valid Google Maps search and directions URLs', () {
    final search = MapLinks.googleMapsSearchUri(
      coordinates: const GeoPoint(latitude: 12.9716, longitude: 77.5946),
    );
    expect(search.host, 'www.google.com');
    expect(search.path, '/maps/search/');
    expect(search.queryParameters['query'], '12.9716,77.5946');

    final dirs = MapLinks.googleMapsDirectionsUri(
      destinationLabel: 'MG Road',
    );
    expect(dirs.path, '/maps/dir/');
    expect(dirs.queryParameters['destination'], 'MG Road');
  });

  testWidgets('SosToolkitScreen builds SOS message with Google Maps link',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SosToolkitScreen(
          driverName: 'Alex',
          selectedLocation: SelectedLocation(
            label: 'Outer Ring Road',
            coordinates: GeoPoint(latitude: 12.97, longitude: 77.59),
          ),
        ),
      ),
    );

    expect(find.text('Roadside Safety Checklist'), findsOneWidget);
    expect(find.textContaining('https://www.google.com/maps/search/'), findsOneWidget);

    await tester.tap(find.text('Hazard warning lights turned ON'));
    await tester.pump();
    expect(find.text('1/4 done'), findsOneWidget);
  });
}
