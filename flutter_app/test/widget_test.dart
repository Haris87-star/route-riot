import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:route_riot/core/auth/auth_provider.dart';
import 'package:route_riot/main.dart';

class FakeAuthNotifier extends StateNotifier<AuthState> implements AuthNotifier {
  FakeAuthNotifier() : super(const AuthState(status: AuthStatus.unauthenticated));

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
  Future<void> logout() async {}

  @override
  Future<void> resetSessionToUnauthenticated({String? reason}) async {
    state = AuthState.initial().copyWith(status: AuthStatus.unauthenticated, errorMessage: reason);
  }
}

void main() {
  testWidgets('Route Riot App boots and mounts successfully', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => FakeAuthNotifier()),
        ],
        child: const RouteRiotApp(),
      ),
    );
    expect(find.byType(RouteRiotApp), findsOneWidget);

    // Allow splash animation and transitions to settle cleanly
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump(const Duration(milliseconds: 500));
  });
}
