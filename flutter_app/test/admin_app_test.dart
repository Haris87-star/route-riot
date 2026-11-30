import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:route_riot/core/auth/auth_provider.dart';
import 'package:route_riot/providers/transit_provider.dart';
import 'package:route_riot/main_admin.dart';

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
  final adminUser = UserModel(
    id: 1,
    fullName: 'Chief Controller',
    email: 'admin@routeriot.bmtc.gov.in',
    role: 'admin',
    accountStatus: 'active',
    isVerified: true,
    primaryApp: 'admin',
    createdAt: DateTime.now(),
  );

  testWidgets('RouteRiotAdminApp in unauthenticated state shows 3-factor Admin Sign In', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => FakeAuthNotifier(
                const AuthState(status: AuthStatus.unauthenticated),
              )),
          backendHealthProvider.overrideWith((ref) => Future.value(true)),
          fleetStatusProvider.overrideWith((ref) => Future.value([])),
        ],
        child: const RouteRiotAdminApp(),
      ),
    );
    await tester.pump();

    expect(find.text('ADMIN ACCESS (3-FACTOR)'), findsOneWidget);
    expect(find.text('Operator Portal Sign In'), findsOneWidget);
  });

  testWidgets('RouteRiotAdminApp in authenticated admin state mounts console with 5 tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => FakeAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: adminUser,
                  accessToken: 'fake_jwt_token',
                ),
              )),
          backendHealthProvider.overrideWith((ref) => Future.value(true)),
          fleetStatusProvider.overrideWith((ref) => Future.value([])),
        ],
        child: const RouteRiotAdminApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Route Riot Admin'), findsOneWidget);
    expect(find.text('Fleet'), findsWidgets);
    expect(find.text('Users'), findsWidgets);
  });
}
