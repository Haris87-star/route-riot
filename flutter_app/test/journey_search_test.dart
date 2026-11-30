import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:route_riot/providers/transit_provider.dart';
import 'package:route_riot/screens/bus_search_screen.dart';
import 'package:route_riot/services/location_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildSearchWidget({bool isKannada = false}) {
    return ProviderScope(
      overrides: [
        kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(isKannada)),
      ],
      child: const MaterialApp(
        home: BusSearchScreen(),
      ),
    );
  }

  testWidgets('BusSearchScreen renders English journey planner with dynamic corridors and no reservation remnants',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildSearchWidget(isKannada: false));
    await tester.pumpAndSettle();

    // Verify Title & Sections
    expect(find.text('Trip Planner & Multi-Modal Pathways'), findsOneWidget);
    expect(find.text('Available Transit Pathways'), findsOneWidget);
    expect(find.text('ORIGIN TERMINAL'), findsOneWidget);
    expect(find.text('DESTINATION'), findsOneWidget);

    // Verify Action button is 'View Live Occupancy'
    expect(find.text('View Live Occupancy'), findsWidgets);

    // Verify strict absence of reservation remnants
    expect(find.textContaining('Reserve Seat'), findsNothing);
    expect(find.textContaining('Guaranteed Seating'), findsNothing);
    expect(find.textContaining('Digital Ticket'), findsNothing);
  });

  testWidgets('BusSearchScreen renders complete Kannada UI when Kannada mode is active',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildSearchWidget(isKannada: true));
    await tester.pumpAndSettle();

    // Verify Kannada Titles & Labels
    expect(find.text('ಪ್ರಯಾಣ ಯೋಜಕ • ಮಾರ್ಗ ಹುಡುಕಾಟ'), findsOneWidget);
    expect(find.text('ಪ್ರಾರಂಭಿಕ ನಿಲ್ದಾಣ (ಮೂಲ)'), findsOneWidget);
    expect(find.text('ಗಮ್ಯಸ್ಥಾನ (ತಲುಪುವ ಸ್ಥಳ)'), findsOneWidget);
    expect(find.text('ಲಭ್ಯವಿರುವ ಪ್ರಯಾಣ ಕಾರಿಡಾರ್‌ಗಳು'), findsOneWidget);
    expect(find.text('ಲೈವ್ ಜನಸಂದಣಿ ವೀಕ್ಷಿಸಿ'), findsWidgets);
  });

  test('BengaluruStopsRegistry searches distinct stop pairs and calculates destination-dependent metrics', () {
    final stops = BengaluruStopsRegistry.allStops;
    expect(stops.isNotEmpty, isTrue);

    // Pair 1: Majestic -> Electronic City
    final majestic = stops.firstWhere((s) => s.name.toLowerCase().contains('majestic'));
    final ecity = stops.firstWhere((s) => s.name.toLowerCase().contains('electronic city'));
    final d1 = LocationService.calculateDistanceMeters(
      startLatitude: majestic.latitude,
      startLongitude: majestic.longitude,
      endLatitude: ecity.latitude,
      endLongitude: ecity.longitude,
    );
    expect(d1, greaterThan(12000.0)); // >12km

    // Pair 2: Silk Board -> Hebbal TTMC
    final silkboard = stops.firstWhere((s) => s.name.toLowerCase().contains('silk board'));
    final hebbal = stops.firstWhere((s) => s.name.toLowerCase().contains('hebbal'));
    final d2 = LocationService.calculateDistanceMeters(
      startLatitude: silkboard.latitude,
      startLongitude: silkboard.longitude,
      endLatitude: hebbal.latitude,
      endLongitude: hebbal.longitude,
    );
    expect(d2, greaterThan(13000.0)); // >13km aerial
    expect((d2 - d1).abs(), greaterThan(100.0)); // Clearly different distances
  });
}
