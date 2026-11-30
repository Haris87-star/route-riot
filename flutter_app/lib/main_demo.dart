import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/constants/api_constants.dart';
import 'core/config/server_config.dart';
import 'core/auth/auth_api_client.dart';
import 'core/auth/auth_provider.dart';
import 'providers/transit_provider.dart';
import 'services/api_client.dart';
import 'demo/demo_state.dart';
import 'demo/demo_radar_canvas.dart';
import 'screens/auth_screens.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String initialBaseUrl = ApiConstants.defaultBaseUrl;
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(ServerConfigNotifier.prefKey);
    if (saved != null && saved.trim().isNotEmpty) {
      initialBaseUrl = ServerConfigNotifier.normalizeUrl(saved);
    }
  } catch (_) {}

  // Synchronize AuthApiClient immediately before runApp
  authApiClient.updateBaseUrl(initialBaseUrl);

  runApp(
    ProviderScope(
      overrides: [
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
      child: const RouteRiotDemoApp(),
    ),
  );
}

class RouteRiotDemoApp extends StatelessWidget {
  const RouteRiotDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Route Riot Demo - Academic Presentation',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff8fafc),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff132c3b)),
      ),
      home: const DemoMainScaffold(),
    );
  }
}

class DemoMainScaffold extends ConsumerStatefulWidget {
  const DemoMainScaffold({super.key});

  @override
  ConsumerState<DemoMainScaffold> createState() => _DemoMainScaffoldState();
}

class _DemoMainScaffoldState extends ConsumerState<DemoMainScaffold> {
  int _currentTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final demoState = ref.watch(demoEngineProvider);
    final isKannada = demoState.isKannada;
    final authState = ref.watch(authProvider);

    // Require authenticated user (with offline grace support for presentation)
    if (!authState.isAuthenticated) {
      if (authState.status == AuthStatus.unverified) {
        return AuthScaffold(
          title: isKannada ? 'ಇಮೇಲ್ ದೃಢೀಕರಣ' : 'Verify Email',
          child: VerifyEmailScreen(
            initialEmail: authState.pendingVerificationEmail,
            onVerified: () => ref.read(authProvider.notifier).checkSession(allowOfflineGrace: true),
          ),
        );
      }
      return AuthScaffold(
        title: isKannada ? 'ಡೆಮೊ ಪ್ರವೇಶ ದೃಢೀಕರಣ' : 'Demo Authentication',
        child: LoginScreen(
          isAdminMode: false,
          onLoginSuccess: () {
            ref.read(authProvider.notifier).checkSession(allowOfflineGrace: true);
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xfff8fafc),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(88),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xffe2e8f0), width: 1)),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // Top Demo Mode Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  color: const Color(0xfffef3c7), // Soft amber
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.school_rounded, size: 13, color: Color(0xff92400e)),
                          const SizedBox(width: 5),
                          Text(
                            authState.isOfflineAuth
                                ? (isKannada
                                    ? 'ಡೆಮೊ ಮೋಡ್ • ಆಫ್‌ಲೈನ್ ದೃಢೀಕರಿಸಲಾಗಿದೆ (${authState.offlineGraceDaysRemaining ?? 7} ದಿನಗಳ ಅವಧಿ)'
                                    : 'DEMO MODE • OFFLINE AUTHENTICATED (${authState.offlineGraceDaysRemaining ?? 7}D GRACE)')
                                : (isKannada
                                    ? 'ಡೆಮೊ ಮೋಡ್ • ಶೈಕ್ಷಣಿಕ ಪ್ರಸ್ತುತಿ (100% ಸ್ವತಂತ್ರ)'
                                    : 'DEMO MODE • ACADEMIC PRESENTATION (100% STANDALONE)'),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xff92400e),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _getScenarioLabel(demoState.scenario, isKannada),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xff92400e),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main App Bar Content
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xff132c3b),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.directions_bus_rounded, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isKannada ? 'ರೂಟ್ ರಯಟ್ ಡೆಮೊ' : 'Route Riot Demo',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xff132c3b),
                            ),
                          ),
                          Text(
                            isKannada ? 'ಜನಸಂದಣಿ ಮುನ್ಸೂಚನೆ & ಮರುನಿರ್ದೇಶನ' : 'Smart Bus Occupancy & Redirection',
                            style: GoogleFonts.dmSans(fontSize: 10.5, color: const Color(0xff64748b)),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Language Toggle
                      TextButton(
                        onPressed: () {
                          ref.read(demoEngineProvider.notifier).toggleLanguage();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff132c3b),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                        ),
                        child: Text(
                          isKannada ? 'EN' : 'ಕನ್ನಡ',
                          style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      // Reset Button
                      IconButton(
                        icon: const Icon(Icons.restore_rounded, size: 18, color: Color(0xff132c3b)),
                        tooltip: isKannada ? 'ಡೆಮೊ ಮರುಹೊಂದಿಸಿ' : 'Reset Demo',
                        onPressed: () {
                          ref.read(demoEngineProvider.notifier).resetDemo();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xff132c3b),
                              content: Text(isKannada ? 'ಡೆಮೊ ಪುನರಾರಂಭಿಸಲಾಗಿದೆ' : 'Demo reset to baseline.'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                      // Account Profile
                      IconButton(
                        icon: const Icon(Icons.account_circle_outlined, size: 20, color: Color(0xff132c3b)),
                        tooltip: isKannada ? 'ಖಾತೆ ವಿವರಗಳು' : 'Profile & Logout',
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => const UserProfileDialog(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentTabIndex,
        children: const [
          DemoDashboardTab(),
          DemoTripPlannerTab(),
          OfflineTransitRadarView(),
          DemoScenariosTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        onDestinationSelected: (v) => setState(() => _currentTabIndex = v),
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xff132c3b).withValues(alpha: 0.12),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard_rounded),
            label: isKannada ? 'ಫ್ಲೀಟ್' : 'Fleet',
          ),
          NavigationDestination(
            icon: const Icon(Icons.alt_route_outlined),
            selectedIcon: const Icon(Icons.alt_route_rounded),
            label: isKannada ? 'ಮರುನಿರ್ದೇಶನ' : 'Redirection',
          ),
          NavigationDestination(
            icon: const Icon(Icons.radar_outlined),
            selectedIcon: const Icon(Icons.radar_rounded),
            label: isKannada ? 'ಆಫ್‌ಲೈನ್ ರೇಡಾರ್' : 'Radar',
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune_rounded),
            label: isKannada ? 'ಸನ್ನಿವೇಶಗಳು' : 'Scenarios',
          ),
        ],
      ),
    );
  }

  String _getScenarioLabel(DemoScenario sc, bool isKn) {
    switch (sc) {
      case DemoScenario.normal:
        return isKn ? 'ಸನ್ನಿವೇಶ: ಸಾಮಾನ್ಯ ಸಂಚಾರ' : 'Scenario: Normal Flow';
      case DemoScenario.peakHour:
        return isKn ? 'ಸನ್ನಿವೇಶ: ಪೀಕ್ ಅವರ್ ದಟ್ಟಣೆ' : 'Scenario: Peak Congestion';
      case DemoScenario.overcrowdingSurge:
        return isKn ? 'ಸನ್ನಿವೇಶ: ಕ್ರಶ್ ಜನಸಂದಣಿ' : 'Scenario: Overcrowd Surge';
      case DemoScenario.passengerRedirection:
        return isKn ? 'ಸನ್ನಿವೇಶ: ಮರುನಿರ್ದೇಶನ ಸಕ್ರಿಯ' : 'Scenario: Redirection Active';
    }
  }
}

// ============================================================================
// TAB 0: DEMO DASHBOARD (FLEET & REDIRECTION HIGHLIGHT)
// ============================================================================
class DemoDashboardTab extends ConsumerWidget {
  const DemoDashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoState = ref.watch(demoEngineProvider);
    final isKannada = demoState.isKannada;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. AUTOMATIC PASSENGER REDIRECTION BANNER (Triggers on Overcrowding)
        if (demoState.redirectionActive) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xfffef2f2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xffef4444), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xffef4444).withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xffef4444),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.warning_amber_rounded, size: 18, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isKannada
                                ? 'ಕ್ರಶ್ ಜನಸಂದಣಿ ಪತ್ತೆಯಾಗಿದೆ • ಮರುನಿರ್ದೇಶನ ಶಿಫಾರಸು'
                                : 'CRUSH OVERCROWDING DETECTED • REDIRECTION ACTIVE',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xffb91c1c),
                            ),
                          ),
                          Text(
                            isKannada
                                ? 'ಕಾರಿಡಾರ್ 356-C ಜನಸಂದಣಿ >75% ಮೀರಿದೆ. ಸಿಲ್ಕ್ ಬೋರ್ಡ್ ಜ್ಯಾಮ್ ತಪ್ಪಿಸಲು ಪರ್ಯಾಯ ಆಯ್ಕೆಮಾಡಿ.'
                                : 'Route 356-C at 94% capacity. Avoid Silk Board surface bottleneck.',
                            style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff7f1d1d)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xff0f766e), width: 1.2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.alt_route_rounded, size: 20, color: Color(0xff0f766e)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isKannada
                                  ? 'ಸ್ಮಾರ್ಟ್ ಪರ್ಯಾಯ: 356-CW (BETL ಎಕ್ಸ್‌ಪ್ರೆಸ್ ಫ್ಲೈಓವರ್)'
                                  : 'Smart Bypass: 356-CW (Elevated BETL Express)',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xff0f766e),
                              ),
                            ),
                            Text(
                              isKannada
                                  ? 'ಜನಸಂದಣಿ: 38% (ಕಡಿಮೆ) • ಪ್ರಯಾಣ ಉಳಿತಾಯ: 22 ನಿಮಿಷ • ದರ: ₹35'
                                  : 'Crowd: 38% (Low) • Time Saved: 22 mins • Fare: ₹35',
                              style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff334155)),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          // Switch to Trip Planner tab
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isKannada
                                    ? '356-CW ಎಕ್ಸ್‌ಪ್ರೆಸ್ ಬೈಪಾಸ್ ಆರಿಸಲಾಗಿದೆ!'
                                    : 'Selected 356-CW Express Bypass detour!',
                              ),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff0f766e),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          minimumSize: const Size(0, 32),
                        ),
                        child: Text(isKannada ? 'ಬಳಸಿ' : 'Select'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 2. FLEET OVERVIEW HEADER
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isKannada ? 'ಲೈವ್ ಸಿಮ್ಯುಲೇಟೆಡ್ ಫ್ಲೀಟ್ (ಬೆಂಗಳೂರು)' : 'LIVE SIMULATED FLEET (BENGALURU)',
              style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xff132c3b)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xff0f766e).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${demoState.buses.length} ${isKannada ? 'ವಾಹನಗಳು' : 'Vehicles Active'}',
                style: GoogleFonts.spaceGrotesk(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xff0f766e)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. FLEET CARDS
        ...demoState.buses.map((bus) => _buildDemoBusCard(bus, isKannada, ref)),

        const SizedBox(height: 14),

        // 4. DEMO NOTICE CARD
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xffe2e8f0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xff64748b)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isKannada
                      ? 'ಸೂಚನೆ: ಈ ಅಪ್ಲಿಕೇಶನ್ ಪ್ರಸ್ತುತಿಗಾಗಿ ಸ್ಥಳೀಯವಾಗಿ ಸಿಮ್ಯುಲೇಟ್ ಮಾಡಿದ ಡೇಟಾವನ್ನು ಬಳಸುತ್ತದೆ. ಪ್ರೊಡಕ್ಷನ್ ಸರ್ವರ್‌ಗೆ ಯಾವುದೇ ಡೇಟಾ ರವಾನೆಯಾಗುವುದಿಲ್ಲ.'
                      : 'Academic Notice: Standalone demonstration client using deterministic local simulation. No telemetry is sent to production database.',
                  style: GoogleFonts.dmSans(fontSize: 10.5, color: const Color(0xff64748b)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDemoBusCard(DemoBus bus, bool isKannada, WidgetRef ref) {
    final crowdColor = OfflineTransitRadarView.getCrowdColor(bus.crowdStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: bus.occupancyPercentage >= 85 ? const Color(0xffef4444) : const Color(0xffe2e8f0),
          width: bus.occupancyPercentage >= 85 ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xff132c3b),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      bus.routeCode,
                      style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    bus.licensePlate,
                    style: GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xff64748b)),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: crowdColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${bus.occupancyPercentage}% ${bus.crowdStatus}',
                  style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: crowdColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            bus.corridorName,
            style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xff1e293b)),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 13, color: Color(0xff64748b)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${bus.currentStop} → ${bus.nextStop}',
                  style: GoogleFonts.dmSans(fontSize: 11.5, color: const Color(0xff64748b)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Occupancy progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: bus.occupancyRatio.clamp(0.0, 1.0),
              backgroundColor: const Color(0xffe2e8f0),
              color: crowdColor,
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${isKannada ? 'ಪ್ರಯಾಣಿಕರು' : 'Occupancy'}: ${bus.passengerCount} / ${bus.capacity} seats',
                style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xff0284c7)),
              ),
              Text(
                '${isKannada ? 'ವೇಗ' : 'Speed'}: ${bus.speedKmh.toStringAsFixed(1)} km/h',
                style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff94a3b8)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 1: DEMO TRIP PLANNER (SMART PASSENGER REDIRECTION COMPARISON)
// ============================================================================
class DemoTripPlannerTab extends ConsumerStatefulWidget {
  const DemoTripPlannerTab({super.key});

  @override
  ConsumerState<DemoTripPlannerTab> createState() => _DemoTripPlannerTabState();
}

class _DemoTripPlannerTabState extends ConsumerState<DemoTripPlannerTab> {
  String _selectedOrigin = 'Kempegowda Bus Station (Majestic)';
  String _selectedDestination = 'Electronic City Phase 1';

  @override
  Widget build(BuildContext context) {
    final demoState = ref.watch(demoEngineProvider);
    final isKannada = demoState.isKannada;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Journey Selector Header
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xffe2e8f0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isKannada ? 'ಪ್ರಯಾಣ ಯೋಜನೆ & ಮರುನಿರ್ದೇಶನ' : 'JOURNEY PLANNER & SMART REDIRECTION',
                style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xff132c3b)),
              ),
              const SizedBox(height: 10),
              _buildStopSelector(isKannada ? 'ಪ್ರಾರಂಭಿಕ ನಿಲ್ದಾಣ' : 'Origin Stop', _selectedOrigin, (val) {
                setState(() => _selectedOrigin = val);
              }),
              const SizedBox(height: 8),
              _buildStopSelector(isKannada ? 'ಗಮ್ಯಸ್ಥಾನ' : 'Destination Stop', _selectedDestination, (val) {
                setState(() => _selectedDestination = val);
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Itinerary Comparison Cards
        Text(
          isKannada ? 'ಲಭ್ಯವಿರುವ ಮಾರ್ಗಗಳು & ಜನಸಂದಣಿ ವಿಶ್ಲೇಷಣೆ' : 'AVAILABLE ROUTES & CROWD ANALYSIS',
          style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xff132c3b)),
        ),
        const SizedBox(height: 8),

        // 1. Primary Direct Route (Overcrowded when in peak / crush)
        _buildItineraryCard(
          title: isKannada ? 'ಮುಖ್ಯ ಮಾರ್ಗ (356-C ವಜ್ರ)' : 'Primary Direct Route (Route 356-C)',
          routeCode: '356-C',
          serviceType: 'BMTC Vajra AC Bus',
          crowdPct: demoState.redirectionActive ? 92 : 45,
          crowdStatus: demoState.redirectionActive ? 'CRUSH LOAD' : 'LOW CROWD',
          durationMins: 64,
          fare: 80.0,
          benefit: isKannada
              ? 'ಹೊಸೂರು ರಸ್ತೆ ಹೆದ್ದಾರಿಯಲ್ಲಿ ಸಂಚಾರ ದಟ್ಟಣೆ ಸಾಧ್ಯತೆ'
              : 'Subject to heavy surface jam at Central Silk Board',
          isRecommended: !demoState.redirectionActive,
          isKannada: isKannada,
        ),
        const SizedBox(height: 10),

        // 2. Smart Redirection Bypass Detour
        _buildItineraryCard(
          title: isKannada ? 'ಸ್ಮಾರ್ಟ್ ಬೈಪಾಸ್ (356-CW ಎಲಿವೇಟೆಡ್ ಫ್ಲೈಓವರ್)' : 'Smart Redirection Detour (Route 356-CW)',
          routeCode: '356-CW',
          serviceType: 'BETL Express Elevated Flyover',
          crowdPct: 38,
          crowdStatus: 'LOW CROWD',
          durationMins: 42,
          fare: 80.0,
          benefit: isKannada
              ? 'ಸಿಲ್ಕ್ ಬೋರ್ಡ್ ಸಿಗ್ನಲ್ ತಪ್ಪಿಸುತ್ತದೆ (22 ನಿಮಿಷ ಉಳಿತಾಯ!)'
              : 'Direct flyover bypass (Saves 22 mins, avoid Silk Board jam)',
          isRecommended: demoState.redirectionActive,
          isKannada: isKannada,
        ),
        const SizedBox(height: 10),

        // 3. Multi-Modal Metro Feeder
        _buildItineraryCard(
          title: isKannada ? 'ನಮ್ಮ ಮೆಟ್ರೋ + ಫೀಡರ್ ಕನೆಕ್ಷನ್' : 'Namma Metro Green Line + Feeder',
          routeCode: 'METRO-L1',
          serviceType: 'Multi-Modal Rail + Bus',
          crowdPct: 34,
          crowdStatus: 'LOW CROWD',
          durationMins: 44,
          fare: 35.0,
          benefit: isKannada
              ? 'ಹವಾ-ನಿಯಂತ್ರಿತ ರೈಲು, ಶೂನ್ಯ ರಸ್ತೆ ಟ್ರಾಫಿಕ್ & ಕಡಿಮೆ ದರ'
              : 'Air-conditioned rail, zero surface traffic & lowest fare',
          isRecommended: false,
          isKannada: isKannada,
        ),
      ],
    );
  }

  Widget _buildStopSelector(String label, String value, ValueChanged<String> onChanged) {
    const stops = [
      'Kempegowda Bus Station (Majestic)',
      'Central Silk Board',
      'Electronic City Phase 1',
      'Hebbal Bus Station',
      'Kadugodi ITPL',
    ];

    return DropdownButtonFormField<String>(
      value: stops.contains(value) ? value : stops.first,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff64748b)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: const Color(0xfff8fafc),
      ),
      items: stops
          .map((s) => DropdownMenuItem(
                value: s,
                child: Text(s, style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w600)),
              ))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  Widget _buildItineraryCard({
    required String title,
    required String routeCode,
    required String serviceType,
    required int crowdPct,
    required String crowdStatus,
    required int durationMins,
    required double fare,
    required String benefit,
    required bool isRecommended,
    required bool isKannada,
  }) {
    final color = crowdPct > 80 ? const Color(0xffef4444) : const Color(0xff0f766e);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isRecommended ? const Color(0xff0f766e) : const Color(0xffe2e8f0),
          width: isRecommended ? 2.0 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isRecommended ? const Color(0xff0f766e) : const Color(0xff132c3b),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      routeCode,
                      style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    serviceType,
                    style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff64748b)),
                  ),
                ],
              ),
              if (isRecommended)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xff0f766e).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isKannada ? '★ ಶಿಫಾರಸು ಮಾಡಲಾಗಿದೆ' : '★ RECOMMENDED',
                    style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: const Color(0xff0f766e)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xff1e293b)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$crowdPct% ($crowdStatus)',
                  style: GoogleFonts.spaceGrotesk(fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '⏱ $durationMins mins',
                style: GoogleFonts.spaceGrotesk(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xff334155)),
              ),
              const SizedBox(width: 8),
              Text(
                '₹${fare.toStringAsFixed(0)}',
                style: GoogleFonts.spaceGrotesk(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xff0284c7)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xfff8fafc),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xff64748b)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    benefit,
                    style: GoogleFonts.dmSans(fontSize: 10.5, color: const Color(0xff475569)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 3: DEMO SCENARIO CONTROL CENTER
// ============================================================================
class DemoScenariosTab extends ConsumerWidget {
  const DemoScenariosTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoState = ref.watch(demoEngineProvider);
    final notifier = ref.read(demoEngineProvider.notifier);
    final isKannada = demoState.isKannada;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Scenario Header
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xffe2e8f0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isKannada ? 'ಡೆಮೊ ಸನ್ನಿವೇಶ ನಿಯಂತ್ರಣ ಕೇಂದ್ರ' : 'DEMO SCENARIO CONTROL CENTER',
                style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xff132c3b)),
              ),
              const SizedBox(height: 4),
              Text(
                isKannada
                    ? 'ಮೆಂಟರ್ ಪ್ರಸ್ತುತಿಗಾಗಿ ನೈಜ ಸಮಯದ ಸನ್ನಿವೇಶಗಳನ್ನು ಪ್ರದರ್ಶಿಸಲು ಆಯ್ಕೆಮಾಡಿ.'
                    : 'Select transit scenarios for presentation evaluation. Instantly alters crowd & triggers redirection.',
                style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff64748b)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Scenario 1: Normal Traffic
        _buildScenarioCard(
          context: context,
          title: isKannada ? '1. ಸಾಮಾನ್ಯ ಸಂಚಾರ (ಆಪ್ಟಿಮಲ್)' : '1. Normal Traffic (Optimal Flow)',
          desc: isKannada
              ? 'ಮಧ್ಯಮ ಜನಸಂದಣಿ (~35-45%), ಸಾಮಾನ್ಯ ವೇಗ, ಯಾವುದೇ ಜ್ಯಾಮ್ ಇಲ್ಲ.'
              : 'Moderate crowd (~35-45%), steady on-time bus movement, green crowd status.',
          scenario: DemoScenario.normal,
          current: demoState.scenario,
          onTap: () => notifier.setScenario(DemoScenario.normal),
          color: const Color(0xff0f766e),
        ),
        const SizedBox(height: 10),

        // Scenario 2: Peak Hour Congestion
        _buildScenarioCard(
          context: context,
          title: isKannada ? '2. ಪೀಕ್ ಅವರ್ ದಟ್ಟಣೆ (ಬೆಳಿಗ್ಗೆ/ಸಂಜೆ ರಶ್)' : '2. Peak-Hour Congestion (Rush Hour)',
          desc: isKannada
              ? 'ಹೆಚ್ಚಿನ ಜನಸಂದಣಿ (~70-75%), ನಿಧಾನ ಸಂಚಾರ, ಹಳದಿ ಎಚ್ಚರಿಕೆ.'
              : 'Elevated crowd (~70-75%), highway delays, yellow moderate alert.',
          scenario: DemoScenario.peakHour,
          current: demoState.scenario,
          onTap: () => notifier.setScenario(DemoScenario.peakHour),
          color: const Color(0xffd97706),
        ),
        const SizedBox(height: 10),

        // Scenario 3: Overcrowding Surge
        _buildScenarioCard(
          context: context,
          title: isKannada ? '3. ಕ್ರಶ್ ಓವರ್‌ಕ್ರೌಡಿಂಗ್ (92% ಭರ್ತಿ)' : '3. Overcrowding Surge (92% Crush Load)',
          desc: isKannada
              ? 'ಪೂರ್ಣ ಸಾಮರ್ಥ್ಯ, ಬಸ್ಸುಗಳಲ್ಲಿ ನಿಲ್ಲಲು ಜಾಗವಿಲ್ಲ, ಕೆಂಪು ಕ್ರಶ್ ಅಲರ್ಟ್.'
              : 'Crush load (92%), full capacity warning, critical red alert badge.',
          scenario: DemoScenario.overcrowdingSurge,
          current: demoState.scenario,
          onTap: () => notifier.setScenario(DemoScenario.overcrowdingSurge),
          color: const Color(0xffdc2626),
        ),
        const SizedBox(height: 10),

        // Scenario 4: Automatic Redirection Active
        _buildScenarioCard(
          context: context,
          title: isKannada ? '4. ಸ್ಮಾರ್ಟ್ ಮರುನಿರ್ದೇಶನ ಸಕ್ರಿಯ' : '4. Automatic Passenger Redirection',
          desc: isKannada
              ? 'ಕ್ರಶ್ ಮಾರ್ಗ 356-C ತಪ್ಪಿಸಲು BETL ಫ್ಲೈಓವರ್ ಬೈಪಾಸ್ ಶಿಫಾರಸು ಸಕ್ರಿಯ.'
              : 'Triggers smart detour on Route 356-C, promoting BETL Express flyover bypass.',
          scenario: DemoScenario.passengerRedirection,
          current: demoState.scenario,
          onTap: () => notifier.setScenario(DemoScenario.passengerRedirection),
          color: const Color(0xff7c3aed),
        ),
        const SizedBox(height: 14),

        // Threshold Slider Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xffe2e8f0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKannada ? 'ಮರುನಿರ್ದೇಶನ ಮಿತಿ (ಥ್ರೆಶೋಲ್ಡ್)' : 'Redirection Trigger Threshold',
                    style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xff132c3b)),
                  ),
                  Text(
                    '${(demoState.redirectionThreshold * 100).round()}%',
                    style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xff0f766e)),
                  ),
                ],
              ),
              Slider(
                value: demoState.redirectionThreshold,
                min: 0.50,
                max: 0.95,
                divisions: 9,
                activeColor: const Color(0xff0f766e),
                onChanged: (v) => notifier.setThreshold(v),
              ),
              Text(
                isKannada
                    ? 'ಬಸ್ ಜನಸಂದಣಿ ಈ ಮಿತಿಯನ್ನು ಮೀರಿದಾಗ ಸ್ಮಾರ್ಟ್ ಬೈಪಾಸ್ ಶಿಫಾರಸು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಸಕ್ರಿಯಗೊಳ್ಳುತ್ತದೆ.'
                    : 'When bus crowd crosses this threshold, smart passenger detour is automatically broadcasted.',
                style: GoogleFonts.dmSans(fontSize: 10.5, color: const Color(0xff64748b)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Step & Reset Controls
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: Text(isKannada ? 'ಸಿಮ್ಯುಲೇಶನ್ ಹೆಜ್ಜೆ (+4s)' : 'Step Sim (+4s)'),
                onPressed: () => notifier.stepSimulation(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  side: const BorderSide(color: Color(0xff132c3b)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.restore_rounded, size: 16),
                label: Text(isKannada ? 'ಮರುಹೊಂದಿಸಿ' : 'Reset Demo'),
                onPressed: () {
                  notifier.resetDemo();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isKannada ? 'ಡೆಮೊ ಪುನರಾರಂಭಿಸಲಾಗಿದೆ' : 'Demo reset to baseline.'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff132c3b),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScenarioCard({
    required BuildContext context,
    required String title,
    required String desc,
    required DemoScenario scenario,
    required DemoScenario current,
    required VoidCallback onTap,
    required Color color,
  }) {
    final isSelected = scenario == current;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : const Color(0xffe2e8f0),
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? color : const Color(0xff1e293b),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    desc,
                    style: GoogleFonts.dmSans(fontSize: 11, color: const Color(0xff64748b)),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}
