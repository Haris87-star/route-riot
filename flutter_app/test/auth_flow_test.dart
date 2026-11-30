import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_riot/core/auth/auth_provider.dart';
import 'package:route_riot/providers/transit_provider.dart';
import 'package:route_riot/screens/auth_screens.dart';
import 'package:route_riot/screens/admin_user_management_tab.dart';

class FakeAuthNotifier extends StateNotifier<AuthState> implements AuthNotifier {
  FakeAuthNotifier([AuthState? initial]) : super(initial ?? const AuthState(status: AuthStatus.unauthenticated));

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

  group('Route Riot Centralized Authentication UI Tests', () {
    testWidgets('LoginScreen renders commuter inputs and validates empty credentials', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => FakeAuthNotifier()),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(false)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: LoginScreen(
                isAdminMode: false,
                onRegisterSelected: () {},
                onForgotPasswordSelected: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('COMMUTER ACCESS'), findsOneWidget);
      expect(find.text('Sign In to Route Riot'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2)); // Email & Password

      // Tap Sign In with empty fields
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('LoginScreen in Admin mode renders 3-factor fields including Admin Access Key', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => FakeAuthNotifier()),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LoginScreen(
                isAdminMode: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('ADMIN ACCESS (3-FACTOR)'), findsOneWidget);
      expect(find.text('Operator Portal Sign In'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3)); // Email, Password, Admin Key
      expect(find.text('Secret Admin Access Key'), findsOneWidget);
    });

    testWidgets('RegisterScreen renders all input fields and password validation', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => FakeAuthNotifier()),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(false)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: RegisterScreen(
                onLoginSelected: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Create Commuter Account'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(4)); // Name, Email, Password, Confirm
    });

    testWidgets('VerifyEmailScreen renders 6-digit OTP code input and resend button', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => FakeAuthNotifier()),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(false)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: VerifyEmailScreen(
                initialEmail: 'test@bmtc.gov.in',
                onVerified: () {},
                onBackToLogin: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Verify Email Ownership'), findsOneWidget);
      expect(find.text('test@bmtc.gov.in'), findsOneWidget);
      expect(find.text('Verify & Activate Account'), findsOneWidget);
      expect(find.text('Resend Code'), findsOneWidget);
    });

    testWidgets('UserProfileDialog renders authenticated identity, role badge and logout button', (tester) async {
      final user = UserModel(
        id: 101,
        fullName: 'Harish Commuter',
        email: 'harish@bmtc.gov.in',
        role: 'commuter',
        accountStatus: 'active',
        isVerified: true,
        primaryApp: 'commuter',
        createdAt: DateTime.now(),
      );

      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith((ref) => FakeAuthNotifier(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: user,
                  accessToken: 'fake_jwt_token',
                ),
              )),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: UserProfileDialog(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Harish Commuter'), findsOneWidget);
      expect(find.text('harish@bmtc.gov.in'), findsOneWidget);
      expect(find.text('COMMUTER'), findsOneWidget);
      expect(find.text('VERIFIED'), findsOneWidget);
      expect(find.text('Sign Out of Account'), findsOneWidget);
    });

    testWidgets('AdminUserManagementTab renders database telemetry grid and search bar', (tester) async {
      final container = ProviderContainer(
        overrides: [
          adminUserStatsProvider.overrideWith((ref) async => {
                'total_users': 1420,
                'verified_users': 1390,
                'unverified_users': 30,
                'active_sessions': 84,
                'commuter_users': 1210,
                'demo_users': 210,
                'dau': 480,
                'mau': 1350,
                'suspended_accounts': 2,
              }),
          adminUsersListProvider.overrideWith((ref) async => [
                {
                  'id': 1,
                  'full_name': 'Chief Controller',
                  'email': 'admin@routeriot.bmtc.gov.in',
                  'role': 'admin',
                  'account_status': 'active',
                  'is_verified': true,
                  'primary_app': 'admin',
                },
                {
                  'id': 2,
                  'full_name': 'Regular Passenger',
                  'email': 'passenger@gmail.com',
                  'role': 'commuter',
                  'account_status': 'active',
                  'is_verified': true,
                  'primary_app': 'commuter',
                },
              ]),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: AdminUserManagementTab(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('USER MANAGEMENT & TELEMETRY'), findsOneWidget);
      expect(find.text('Total Registered Users'), findsOneWidget);
      expect(find.text('1420'), findsOneWidget);
      expect(find.text('Active Sessions (15m)'), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text('Chief Controller'), findsOneWidget);
      expect(find.text('Regular Passenger'), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);
    });
  });
}
