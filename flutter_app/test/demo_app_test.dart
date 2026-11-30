import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_riot/core/auth/auth_provider.dart';
import 'package:route_riot/main_demo.dart';
import 'package:route_riot/demo/demo_state.dart';

class FakeAuthNotifier extends StateNotifier<AuthState> implements AuthNotifier {
  FakeAuthNotifier(super.state);

  @override
  Future<void> checkSession({bool allowOfflineGrace = false}) async {}

  @override
  Future<bool> login({required String email, required String password, String appType = 'commuter'}) async => true;

  @override
  Future<bool> adminLogin({required String email, required String password, required String adminAccessKey}) async => true;

  @override
  Future<bool> register({required String fullName, required String email, required String password, String appType = 'commuter'}) async => true;

  @override
  Future<bool> verifyEmail({required String email, required String otpCode}) async => true;

  @override
  Future<bool> resendVerification(String email) async => true;

  @override
  Future<bool> forgotPassword(String email) async => true;

  @override
  Future<bool> resetPassword({required String email, required String otpCode, required String newPassword}) async => true;

  @override
  Future<void> logout() async {
    state = AuthState.initial().copyWith(status: AuthStatus.unauthenticated);
  }

  @override
  Future<void> resetSessionToUnauthenticated({String? reason}) async {
    state = AuthState.initial().copyWith(status: AuthStatus.unauthenticated, errorMessage: reason);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final demoUser = UserModel(
    id: 10,
    fullName: 'Demo Presenter',
    email: 'demo@routeriot.bmtc.gov.in',
    role: 'demo',
    accountStatus: 'active',
    isVerified: true,
    primaryApp: 'demo',
    createdAt: DateTime.now(),
  );

  final authOverride = authProvider.overrideWith((ref) => FakeAuthNotifier(
        AuthState(
          status: AuthStatus.offlineAuthenticated,
          user: demoUser,
          accessToken: 'fake_demo_token',
          offlineGraceDaysRemaining: 7,
        ),
      ));

  group('Route Riot Demo Standalone Application Tests', () {
    testWidgets('RouteRiotDemoApp boots, renders demo banner and fleet dashboard',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authOverride],
          child: const RouteRiotDemoApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Check header and demo banner
      expect(find.textContaining('DEMO MODE'), findsOneWidget);
      expect(find.text('Route Riot Demo'), findsOneWidget);
      expect(find.text('LIVE SIMULATED FLEET (BENGALURU)'), findsOneWidget);

      // Verify buses rendered
      expect(find.text('356-C'), findsOneWidget);
      expect(find.text('500-D'), findsOneWidget);
      expect(find.text('335-E'), findsOneWidget);
    });

    testWidgets('Language toggle switches between English and Kannada cleanly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authOverride],
          child: const RouteRiotDemoApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tap Kannada toggle button
      final knButton = find.text('ಕನ್ನಡ');
      expect(knButton, findsOneWidget);
      await tester.tap(knButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify localized labels
      expect(find.text('ರೂಟ್ ರಯಟ್ ಡೆಮೊ'), findsOneWidget);
      expect(find.text('ಲೈವ್ ಸಿಮ್ಯುಲೇಟೆಡ್ ಫ್ಲೀಟ್ (ಬೆಂಗಳೂರು)'), findsOneWidget);

      // Toggle back to English
      final enButton = find.text('EN');
      expect(enButton, findsOneWidget);
      await tester.tap(enButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Route Riot Demo'), findsOneWidget);
    });

    testWidgets('Overcrowding scenario triggers Automatic Passenger Redirection banner',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      final container = ProviderContainer(
        overrides: [authOverride],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RouteRiotDemoApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Initially no redirection active in normal scenario
      expect(find.textContaining('CRUSH OVERCROWDING DETECTED'), findsNothing);

      // Trigger Overcrowding Surge scenario
      container.read(demoEngineProvider.notifier).setScenario(DemoScenario.overcrowdingSurge);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Now redirection alert banner must be visible
      expect(find.textContaining('CRUSH OVERCROWDING DETECTED'), findsOneWidget);
      expect(find.textContaining('Smart Bypass: 356-CW'), findsOneWidget);

      container.read(demoEngineProvider.notifier).stopTicker();
      container.dispose();
    });

    testWidgets('Navigation switches between Fleet, Redirection Planner, Radar and Scenarios',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authOverride],
          child: const RouteRiotDemoApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tap Redirection tab
      await tester.tap(find.byIcon(Icons.alt_route_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('JOURNEY PLANNER & SMART REDIRECTION'), findsOneWidget);
      expect(find.text('Primary Direct Route (Route 356-C)'), findsOneWidget);
      expect(find.text('Smart Redirection Detour (Route 356-CW)'), findsOneWidget);

      // Tap Offline Radar tab
      await tester.tap(find.byIcon(Icons.radar_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('OFFLINE VECTOR TRANSIT RADAR'), findsOneWidget);

      // Tap Scenarios tab
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('DEMO SCENARIO CONTROL CENTER'), findsOneWidget);
      expect(find.textContaining('1. Normal Traffic'), findsOneWidget);
      expect(find.textContaining('3. Overcrowding Surge'), findsOneWidget);
      expect(find.text('Redirection Trigger Threshold'), findsOneWidget);
    });

    test('DemoEngineNotifier resetDemo restores initial normal baseline', () {
      final container = ProviderContainer();
      final notifier = container.read(demoEngineProvider.notifier);

      notifier.setScenario(DemoScenario.overcrowdingSurge);
      expect(container.read(demoEngineProvider).scenario, equals(DemoScenario.overcrowdingSurge));
      expect(container.read(demoEngineProvider).redirectionActive, isTrue);

      notifier.resetDemo();
      expect(container.read(demoEngineProvider).scenario, equals(DemoScenario.normal));
      expect(container.read(demoEngineProvider).redirectionActive, isFalse);
      expect(container.read(demoEngineProvider).buses.first.passengerCount, equals(22));

      notifier.stopTicker();
      container.dispose();
    });
  });
}
