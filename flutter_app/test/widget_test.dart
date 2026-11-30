import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:route_riot/main.dart';

void main() {
  testWidgets('Route Riot App boots and mounts successfully', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: RouteRiotApp(),
      ),
    );
    expect(find.byType(RouteRiotApp), findsOneWidget);

    // Allow splash animation and transitions to settle cleanly
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();
  });
}
