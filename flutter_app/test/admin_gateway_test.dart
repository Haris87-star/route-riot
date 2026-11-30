import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:route_riot/main_admin.dart';
import 'package:route_riot/providers/transit_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Admin Gateway & Backend Configuration Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'route_riot_backend_url_v1': 'http://10.171.237.225:8000',
      });
    });

    testWidgets('AdminDatabaseBackendTab renders Gateway Configuration card and controls',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            baseUrlConfigProvider.overrideWith(
              (ref) => BaseUrlNotifier('http://10.171.237.225:8000'),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AdminDatabaseBackendTab(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify Gateway card header exists
      expect(find.text('BACKEND GATEWAY CONFIGURATION'), findsOneWidget);
      expect(find.text('Save & Connect'), findsOneWidget);
      expect(find.text('Test Connection'), findsOneWidget);
      expect(find.text('10.171.237.225 (Wi-Fi)'), findsOneWidget);

      // Verify Database Registry header exists
      expect(find.text('SQLITE DATABASE & TELEMETRY REGISTRY'), findsOneWidget);
      expect(find.text('Flush Local Cache'), findsOneWidget);

      // Verify Endpoint Probe button exists
      expect(find.text('Probe All Endpoints'), findsOneWidget);
    });

    testWidgets('AdminSettingsSheet renders editable gateway input and presets',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            baseUrlConfigProvider.overrideWith(
              (ref) => BaseUrlNotifier('http://10.171.237.225:8000'),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AdminSettingsSheet(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Admin Gateway & Settings'), findsOneWidget);
      expect(find.text('FastAPI Backend Gateway URL'), findsOneWidget);
      expect(find.text('10.171.237.225 (Wi-Fi)'), findsOneWidget);
      expect(find.text('Save & Connect'), findsOneWidget);
      expect(find.text('Test Connection'), findsOneWidget);
    });

    test('BaseUrlNotifier updates and persists new URL', () async {
      final container = ProviderContainer(
        overrides: [
          baseUrlConfigProvider.overrideWith(
            (ref) => BaseUrlNotifier('http://10.171.237.225:8000'),
          ),
        ],
      );

      final notifier = container.read(baseUrlConfigProvider.notifier);
      expect(container.read(baseUrlConfigProvider), equals('http://10.171.237.225:8000'));

      await notifier.setUrl('http://192.168.1.50:8000');
      expect(container.read(baseUrlConfigProvider), equals('http://192.168.1.50:8000'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('route_riot_backend_url_v1'), equals('http://192.168.1.50:8000'));
    });
  });
}
