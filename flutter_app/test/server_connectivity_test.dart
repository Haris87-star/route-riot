import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:route_riot/core/config/server_config.dart';
import 'package:route_riot/core/auth/auth_provider.dart';
import 'package:route_riot/core/auth/auth_api_client.dart';
import 'package:route_riot/core/auth/secure_token_storage.dart';
import 'package:route_riot/providers/transit_provider.dart';
import 'package:route_riot/widgets/server_connection_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Route Riot Pre-Authentication Server Connectivity Regression Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    // Test 1: First-launch server configuration
    test('1. First-launch initializes authoritative default server URL (10.99.158.191:8000)', () async {
      final notifier = ServerConfigNotifier();
      expect(notifier.state.baseUrl, equals('http://10.99.158.191:8000'));
      expect(notifier.state.isLocalDevelopment, isTrue);
      expect(notifier.state.isValid, isTrue);
      expect(notifier.state.validationError, isNull);
    });

    // Test 2: Stale backend IP recovery before login
    test('2. Stale backend IP recovery updates active URL and normalizes slashes', () async {
      SharedPreferences.setMockInitialValues({
        'route_riot_backend_url_v1': 'http://10.171.237.225:8000/',
      });

      final notifier = ServerConfigNotifier();
      await notifier.loadFromPrefs();
      // Initially loaded stale IP
      expect(notifier.state.baseUrl, equals('http://10.171.237.225:8000'));

      // User changes to new live backend IP before logging in
      final success = await notifier.setBaseUrl('http://10.99.158.191:8000');
      expect(success, isTrue);
      expect(notifier.state.baseUrl, equals('http://10.99.158.191:8000'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ServerConfigNotifier.prefKey), equals('http://10.99.158.191:8000'));
    });

    // Test 3: Backend URL persistence after application restart
    test('3. Persisted backend URL survives simulated application restart', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(ServerConfigNotifier.prefKey, 'http://10.99.158.191:8000');

      // Second launch simulation
      final secondLaunchNotifier = ServerConfigNotifier();
      expect(secondLaunchNotifier.state.baseUrl, equals('http://10.99.158.191:8000'));
    });

    // Test 4: Correct API client URL updates
    test('4. Both ApiClient and AuthApiClient receive updated base URLs immediately', () async {
      final testAuthClient = AuthApiClient(baseUrl: 'http://10.171.237.225:8000');
      final notifier = ServerConfigNotifier('http://10.171.237.225:8000', null, testAuthClient);

      expect(testAuthClient.baseUrl, equals('http://10.171.237.225:8000'));

      await notifier.setBaseUrl('http://10.99.158.191:8000');
      expect(testAuthClient.baseUrl, equals('http://10.99.158.191:8000'));

      // Test Riverpod provider sync
      final container = ProviderContainer(
        overrides: [
          serverConfigProvider.overrideWith((ref) => notifier),
          baseUrlConfigProvider.overrideWith((ref) => BaseUrlNotifier('http://10.99.158.191:8000')),
        ],
      );

      final client = container.read(apiClientProvider);
      expect(client.baseUrl, equals('http://10.99.158.191:8000'));
    });

    // Test 5: Network timeout error handling (never reports invalid credentials)
    test('5. Network timeout produces server unreachable diagnosis, NOT invalid credentials', () async {
      final timeoutDio = Dio(BaseOptions(baseUrl: 'http://10.99.158.191:8000'));
      timeoutDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionTimeout,
                message: 'Connection timed out',
              ),
            );
          },
        ),
      );

      final testAuthClient = AuthApiClient(dio: timeoutDio, baseUrl: 'http://10.99.158.191:8000');
      final authNotifier = AuthNotifier(api: testAuthClient);

      // Attempt admin login
      final result = await authNotifier.adminLogin(
        email: 'admin@bmtc.gov.in',
        password: 'AdminPassword123!',
        adminAccessKey: 'KEY_123',
      );

      expect(result, isFalse);
      expect(authNotifier.state.status, equals(AuthStatus.unauthenticated));
      expect(authNotifier.state.errorMessage, isNotNull);
      // Critical check: Message must mention connection timeout and server IP, NOT invalid credentials
      expect(authNotifier.state.errorMessage, contains('Connection timed out'));
      expect(authNotifier.state.errorMessage, contains('10.99.158.191:8000'));
      expect(authNotifier.state.errorMessage, isNot(contains('Invalid administrative credentials')));
    });

    // Test 6: Admin authentication request routing
    test('6. Admin authentication routes correctly and handles connection refusal', () async {
      final errorDio = Dio(BaseOptions(baseUrl: 'http://10.99.158.191:8000'));
      errorDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                message: 'Connection refused on port 8000',
              ),
            );
          },
        ),
      );

      final testAuthClient = AuthApiClient(dio: errorDio, baseUrl: 'http://10.99.158.191:8000');
      final authNotifier = AuthNotifier(api: testAuthClient);

      final result = await authNotifier.adminLogin(
        email: 'admin@bmtc.gov.in',
        password: 'secretPassword',
        adminAccessKey: 'ADM_KEY',
      );

      expect(result, isFalse);
      expect(authNotifier.state.errorMessage, contains('Cannot reach backend server'));
      expect(authNotifier.state.errorMessage, contains('10.99.158.191:8000'));
    });

    // Test 7: Commuter registration request routing
    test('7. Commuter registration catches network connection failure without generic error', () async {
      final errorDio = Dio(BaseOptions(baseUrl: 'http://10.99.158.191:8000'));
      errorDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                message: 'SocketException: Host unreachable',
              ),
            );
          },
        ),
      );

      final testAuthClient = AuthApiClient(dio: errorDio, baseUrl: 'http://10.99.158.191:8000');
      final authNotifier = AuthNotifier(api: testAuthClient);

      final result = await authNotifier.register(
        fullName: 'Harish Commuter',
        email: 'harish@commuter.com',
        password: 'Password123!',
      );

      expect(result, isFalse);
      expect(authNotifier.state.errorMessage, contains('Cannot reach backend server'));
      expect(authNotifier.state.errorMessage, contains('10.99.158.191:8000'));
    });

    // Test 8: OTP verification request routing
    test('8. OTP verification failure accurately reports connection or verification issues', () async {
      final mockDio = Dio(BaseOptions(baseUrl: 'http://10.99.158.191:8000'));
      mockDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 400,
                  data: {'detail': 'Invalid or expired 6-digit verification code.'},
                ),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );

      final testAuthClient = AuthApiClient(dio: mockDio, baseUrl: 'http://10.99.158.191:8000');
      final authNotifier = AuthNotifier(api: testAuthClient);

      final result = await authNotifier.verifyEmail(
        email: 'user@commuter.com',
        otpCode: '999999',
      );

      expect(result, isFalse);
      expect(authNotifier.state.errorMessage, equals('Invalid or expired 6-digit verification code.'));
    });

    // Test 9: Demo authentication and offline behavior
    test('9. Demo application honors offline grace without server connection', () async {
      final fakeStorage = SecureTokenStorage();
      await fakeStorage.saveAuthSession(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
        userProfile: {
          'id': 1,
          'full_name': 'Demo User',
          'email': 'demo@routeriot.local',
          'role': 'commuter',
          'account_status': 'active',
          'is_verified': true,
          'primary_app': 'demo',
          'created_at': DateTime.now().toIso8601String(),
        },
      );
      await fakeStorage.saveOfflineGracePeriod(DateTime.now().add(const Duration(days: 5)));

      // Dio that simulates no network
      final deadDio = Dio(BaseOptions(baseUrl: 'http://10.99.158.191:8000'));
      deadDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );

      final deadAuthClient = AuthApiClient(dio: deadDio, baseUrl: 'http://10.99.158.191:8000');
      final authNotifier = AuthNotifier(storage: fakeStorage, api: deadAuthClient);

      await authNotifier.checkSession(allowOfflineGrace: true);

      expect(authNotifier.state.status, equals(AuthStatus.offlineAuthenticated));
      expect(authNotifier.state.user?.fullName, equals('Demo User'));
      expect(authNotifier.state.offlineGraceDaysRemaining, isNotNull);
    });

    // Test 10: Backend origin switching and token isolation
    test('10. Changing backend origin clears session tokens and resets active auth', () async {
      final fakeStorage = SecureTokenStorage();
      await fakeStorage.saveAuthSession(
        accessToken: 'initial_token_server_a',
        refreshToken: 'refresh_server_a',
        userProfile: {'id': 1, 'full_name': 'Test User', 'email': 'test@a.com', 'role': 'commuter'},
      );

      final notifier = ServerConfigNotifier('http://10.99.158.191:8000', fakeStorage);

      // Verify tokens exist initially
      expect(await fakeStorage.getAccessToken(), equals('initial_token_server_a'));

      // Switch to a new server origin
      await notifier.setBaseUrl('http://192.168.1.100:8000');

      // Tokens MUST be cleared
      expect(await fakeStorage.getAccessToken(), isNull);
      expect(await fakeStorage.getRefreshToken(), isNull);
      expect(await fakeStorage.getUserProfile(), isNull);
    });

    // Test 11: English and Kannada connection settings UI
    testWidgets('11. ServerConnectionDialog renders localized settings and presets in both languages',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;

      // English test
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('en_scope'),
          overrides: [
            serverConfigProvider.overrideWith((ref) => ServerConfigNotifier('http://10.99.158.191:8000')),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ServerConnectionDialog(key: ValueKey('en_dialog')),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Server Connection Settings'), findsOneWidget);
      expect(find.text('Save & Connect'), findsOneWidget);
      expect(find.text('Test Connection'), findsOneWidget);
      expect(find.text('10.99.158.191 (Current Wi-Fi)'), findsOneWidget);

      // Kannada test
      SharedPreferences.setMockInitialValues({'route_riot_kannada_mode': true});
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('kn_scope'),
          overrides: [
            serverConfigProvider.overrideWith((ref) => ServerConfigNotifier('http://10.99.158.191:8000')),
            kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(true)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ServerConnectionDialog(key: ValueKey('kn_dialog')),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('ಸರ್ವರ್ ಸಂಪರ್ಕ ಸಂಯೋಜನೆ'), findsOneWidget);
      expect(find.text('ಉಳಿಸಿ & ಸಂಪರ್ಕಿಸಿ'), findsOneWidget);
      expect(find.text('ಪರೀಕ್ಷಿಸಿ'), findsOneWidget);
    });
  });
}
