import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'widgets/main_scaffold.dart';

// Screens
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/bus_search_screen.dart';
import 'screens/radar_screen.dart';
import 'screens/saved_routes_screen.dart';
import 'screens/live_occupancy_screen.dart';
import 'screens/crowd_prediction_screen.dart';
import 'screens/alternative_routes_screen.dart';
import 'screens/route_detail_screen.dart';
import 'screens/bus_detail_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/about_screen.dart';
import 'screens/bus_stops_directory_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/constants/api_constants.dart';
import 'core/config/server_config.dart';
import 'core/auth/auth_api_client.dart';
import 'core/auth/auth_provider.dart';
import 'services/api_client.dart';
import 'providers/transit_provider.dart';
import 'main_admin.dart';
import 'screens/auth_screens.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool initialKannada = false;
  String initialBaseUrl = ApiConstants.defaultBaseUrl;
  try {
    final prefs = await SharedPreferences.getInstance();
    initialKannada = prefs.getBool(KannadaModeNotifier.prefKey) ?? false;
    final saved = prefs.getString(ServerConfigNotifier.prefKey);
    if (saved != null && saved.trim().isNotEmpty) {
      initialBaseUrl = ServerConfigNotifier.normalizeUrl(saved);
    }
  } catch (_) {}

  // Synchronize pre-authentication API client with persisted server URL
  authApiClient.updateBaseUrl(initialBaseUrl);

  runApp(
    ProviderScope(
      overrides: [
        kannadaModeProvider.overrideWith((ref) => KannadaModeNotifier(initialKannada)),
        serverConfigProvider.overrideWith((ref) => ServerConfigNotifier(initialBaseUrl)),
        baseUrlConfigProvider.overrideWith((ref) => BaseUrlNotifier(initialBaseUrl)),
        apiClientProvider.overrideWith((ref) {
          final config = ref.watch(serverConfigProvider);
          return ApiClient(
            baseUrl: config.baseUrl,
            tokenProvider: () => ref.read(authProvider).accessToken,
          );
        }),
      ],
      child: const RouteRiotApp(),
    ),
  );
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

final _router = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => AuthScaffold(
        title: 'Sign In',
        child: LoginScreen(
          onRegisterSelected: () => context.go('/register'),
          onForgotPasswordSelected: () => context.go('/forgot-password'),
          onLoginSuccess: () => context.go('/home'),
        ),
      ),
    ),
    GoRoute(
      path: '/register',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => AuthScaffold(
        title: 'Register',
        child: RegisterScreen(
          onLoginSelected: () => context.go('/login'),
          onRegistrationSuccess: () => context.go('/verify-email'),
        ),
      ),
    ),
    GoRoute(
      path: '/verify-email',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => AuthScaffold(
        title: 'Verify Email',
        child: VerifyEmailScreen(
          onVerified: () => context.go('/login'),
          onBackToLogin: () => context.go('/login'),
        ),
      ),
    ),
    GoRoute(
      path: '/forgot-password',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => AuthScaffold(
        title: 'Password Recovery',
        child: ForgotPasswordScreen(
          onBackToLogin: () => context.go('/login'),
        ),
      ),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) {
        int index = 0;
        final loc = state.matchedLocation;
        if (loc.startsWith('/routes') || loc.startsWith('/search')) {
          index = 1;
        } else if (loc.startsWith('/radar')) {
          index = 2;
        } else if (loc.startsWith('/saved')) {
          index = 3;
        } else if (loc.startsWith('/settings')) {
          index = 4;
        }
        return MainScaffold(selectedIndex: index, child: child);
      },
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/routes',
          builder: (context, state) => const BusSearchScreen(),
        ),
        GoRoute(
          path: '/search',
          builder: (context, state) => const BusSearchScreen(),
        ),
        GoRoute(
          path: '/radar',
          builder: (context, state) => const RadarScreen(),
        ),
        GoRoute(
          path: '/saved',
          builder: (context, state) => const SavedRoutesScreen(),
        ),
        GoRoute(
          path: '/passes',
          redirect: (context, state) => '/saved',
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    ),
    // Detail, Modal & Bypass Routes
    GoRoute(
      path: '/stops',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const BusStopsDirectoryScreen(),
    ),
    GoRoute(
      path: '/redirection',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AlternativeRoutesScreen(routeCode: '356-C'),
    ),
    GoRoute(
      path: '/alternatives/:routeCode',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final code = state.pathParameters['routeCode'] ?? '356-C';
        return AlternativeRoutesScreen(routeCode: code);
      },
    ),
    GoRoute(
      path: '/cabin/:busId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final busId = state.pathParameters['busId'] ?? 'BUS_356C_VAJRA';
        return LiveOccupancyScreen(busId: busId);
      },
    ),
    GoRoute(
      path: '/occupancy/:busId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final busId = state.pathParameters['busId'] ?? 'BUS_356C_VAJRA';
        return LiveOccupancyScreen(busId: busId);
      },
    ),
    GoRoute(
      path: '/bus/:busId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final busId = state.pathParameters['busId'] ?? 'BUS_356C_VAJRA';
        return BusDetailScreen(busId: busId);
      },
    ),
    GoRoute(
      path: '/routes/:routeId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = state.pathParameters['routeId'] ?? '1';
        return RouteDetailScreen(routeId: id);
      },
    ),
    GoRoute(
      path: '/prediction',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final busId = state.uri.queryParameters['busId'];
        final routeId = state.uri.queryParameters['routeId'];
        return CrowdPredictionScreen(
          initialBusId: busId,
          initialRouteId: routeId,
        );
      },
    ),
    GoRoute(
      path: '/analytics',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AnalyticsScreen(),
    ),
    GoRoute(
      path: '/about',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AboutScreen(),
    ),
    GoRoute(
      path: '/admin',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AdminVisionScreen(),
    ),
  ],
);

class RouteRiotApp extends ConsumerWidget {
  const RouteRiotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Route Riot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,
      routerConfig: _router,
    );
  }
}
