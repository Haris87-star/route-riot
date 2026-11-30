import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:route_riot/main_admin.dart';

void main() {
  testWidgets('RouteRiotAdminApp mounts and renders without null exceptions', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      const ProviderScope(
        child: RouteRiotAdminApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Route Riot Admin'), findsOneWidget);
  });
}
