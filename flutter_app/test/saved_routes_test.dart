import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:route_riot/models/bus_status_model.dart';
import 'package:route_riot/providers/transit_provider.dart';
import 'package:route_riot/screens/saved_routes_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildTestableWidget({
    List<SavedRouteItem>? initialSavedRoutes,
    AsyncValue<List<BusStatusModel>>? mockFleet,
  }) {
    return ProviderScope(
      overrides: [
        if (initialSavedRoutes != null)
          savedRoutesNotifierProvider.overrideWith((ref) {
            final notifier = SavedRoutesNotifier();
            notifier.state = initialSavedRoutes;
            return notifier;
          }),
        if (mockFleet != null)
          fleetStatusProvider.overrideWith((ref) => mockFleet.value ?? []),
      ],
      child: const MaterialApp(
        home: SavedRoutesScreen(),
      ),
    );
  }

  testWidgets('SavedRoutesScreen renders populated list with live fleet occupancy without NoSuchMethodError',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mockBus = BusStatusModel(
      busId: 'BMTC_356C_VAJRA',
      modelName: 'Volvo 9400 B11R',
      routeCode: '356-C',
      routeName: 'Majestic KBS - Electronic City',
      capacity: 55,
      passengerCount: 22,
      occupancyPercentage: 40.0,
      occupancyStatus: 'MODERATE',
      isOvercrowded: false,
      source: 'YOLO26N_CAMERA',
      hasLiveDetection: true,
      busOperationalStatus: 'ACTIVE',
      lastUpdated: DateTime.now(),
    );

    await tester.pumpWidget(
      buildTestableWidget(
        mockFleet: AsyncValue.data([mockBus]),
      ),
    );
    await tester.pumpAndSettle();

    // Verify header and route cards
    expect(find.text('Saved Routes'), findsOneWidget);
    expect(find.text('Daily Commute Corridors'), findsOneWidget);
    expect(find.text('356-C'), findsOneWidget);
    expect(find.text('500-D'), findsOneWidget);
    expect(find.text('335-E'), findsOneWidget);
    expect(find.text('G-2'), findsOneWidget);

    // Verify matching live telemetry badge was applied to 356-C
    expect(find.text('LIVE YOLO'), findsOneWidget);
  });

  testWidgets('SavedRoutesScreen renders empty state when no routes are saved',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        initialSavedRoutes: const [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Saved Routes Found'), findsOneWidget);
    expect(find.text('Find Routes'), findsOneWidget);
  });

  testWidgets('SavedRoutesScreen filter correctly isolates corridors',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pumpAndSettle();

    // Type '500' in search field
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);
    await tester.enterText(searchField, '500');
    await tester.pumpAndSettle();

    expect(find.text('500-D'), findsOneWidget);
    expect(find.text('356-C'), findsNothing);
    expect(find.text('335-E'), findsNothing);
  });

  test('SavedRoutesNotifier persists addition, deletion, and toggle', () async {
    final notifier = SavedRoutesNotifier();
    expect(notifier.state.length, defaultSavedRoutes.length);

    // Toggle removal
    final firstRoute = defaultSavedRoutes.first;
    notifier.toggleRoute(firstRoute);
    expect(notifier.isSaved(firstRoute.routeCode), isFalse);

    // Toggle addition
    notifier.toggleRoute(firstRoute);
    expect(notifier.isSaved(firstRoute.routeCode), isTrue);

    // Explicit removal
    notifier.removeRoute(firstRoute.routeCode);
    expect(notifier.isSaved(firstRoute.routeCode), isFalse);
  });
}
