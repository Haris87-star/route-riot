import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/constants/api_constants.dart';
import 'core/theme/app_theme.dart';
import 'providers/transit_provider.dart';
import 'services/api_client.dart';
import 'services/location_service.dart';
import 'core/auth/auth_provider.dart';
import 'core/auth/auth_api_client.dart';
import 'core/config/server_config.dart';
import 'screens/auth_screens.dart';
import 'screens/admin_user_management_tab.dart';

/// Embedded Vision & Admin Screen for the Commuter App Navigation Shell
class AdminVisionScreen extends StatelessWidget {
  const AdminVisionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        backgroundColor: AppTheme.voidCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Admin Live Camera & Prediction',
          style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSubtle),
        ),
      ),
      body: const AdminYoloVisionTab(),
    );
  }
}

/// Standalone Entry Point for the BMTC Route Riot Fleet Command & Admin App.
/// Provides full administrator controls over the fleet, database, FastAPI backend,
/// YOLO26n + ByteTrack computer vision camera ingest, and AI ML crowd demand models.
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

  // Synchronize AuthApiClient immediately before runApp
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
      child: const RouteRiotAdminApp(),
    ),
  );
}

class RouteRiotAdminApp extends StatelessWidget {
  const RouteRiotAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Route Riot Admin - BMTC Fleet Command',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff5f6f2),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff132c3b)),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff5f6f2),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff132c3b)),
      ),
      themeMode: ThemeMode.light,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        int initialTab = 0;
        final name = (settings.name ?? '').toLowerCase();
        if (name.contains('camera')) {
          initialTab = 1;
        } else if (name.contains('forecast') || name.contains('predict')) {
          initialTab = 2;
        } else if (name.contains('server') || name.contains('database')) {
          initialTab = 3;
        } else if (name.contains('sensor') || name.contains('hardware')) {
          initialTab = 4;
        }
        return MaterialPageRoute(
          builder: (context) => AdminScaffoldScreen(initialTabIndex: initialTab),
          settings: settings,
        );
      },
    );
  }
}

class AdminScaffoldScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  const AdminScaffoldScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<AdminScaffoldScreen> createState() => _AdminScaffoldScreenState();
}

class _AdminScaffoldScreenState extends ConsumerState<AdminScaffoldScreen> {
  late int _currentTabIndex;

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTabIndex;
  }

  void _openAdminSettingsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AdminSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final isOnlineAsync = ref.watch(backendHealthProvider);
    final authState = ref.watch(authProvider);

    // Enforce 3-factor administrator authentication before exposing console
    if (!authState.isAuthenticated || !(authState.user?.isAdmin ?? false)) {
      return AuthScaffold(
        title: isKannada ? 'ನಿರ್ವಾಹಕ ಲಾಗಿನ್' : 'Admin Sign In',
        child: LoginScreen(
          isAdminMode: true,
          onLoginSuccess: () {
            ref.read(authProvider.notifier).checkSession();
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          decoration: const BoxDecoration(
            color: AppTheme.surfaceCard,
            border: Border(bottom: BorderSide(color: AppTheme.borderSubtle, width: 1)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.directions_bus_rounded, color: AppTheme.brandPrimary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isKannada ? 'ರೂಟ್ ರಯಟ್ ನಿರ್ವಾಹಕ' : 'Route Riot Admin',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Row(
                        children: [
                          isOnlineAsync.when(
                            data: (isOnline) => Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isOnline ? AppTheme.statusAvailable : AppTheme.statusModerate,
                                shape: BoxShape.circle,
                              ),
                            ),
                            loading: () => Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: AppTheme.brandPrimary, shape: BoxShape.circle),
                            ),
                            error: (_, __) => Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: AppTheme.statusCrush, shape: BoxShape.circle),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isOnlineAsync.maybeWhen(
                              data: (isOnline) => isOnline
                                  ? (isKannada ? 'ಸರ್ವರ್ ಸಂಪರ್ಕಗೊಂಡಿದೆ' : 'Server connected')
                                  : (isKannada ? 'ಆಫ್‌ಲೈನ್‌' : 'Offline'),
                              orElse: () => isKannada ? 'ಸಂಪರ್ಕಿಸಲಾಗುತ್ತಿದೆ...' : 'Connecting...',
                            ),
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      ref.read(kannadaModeProvider.notifier).state = !isKannada;
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.brandPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                    ),
                    child: Text(
                      isKannada ? 'EN' : 'ಕನ್ನಡ',
                      style: GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 20, color: AppTheme.brandPrimary),
                    tooltip: isKannada ? 'ನವೀಕರಿಸಿ' : 'Refresh',
                    onPressed: () {
                      ref.invalidate(fleetStatusProvider);
                      ref.invalidate(backendHealthProvider);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 1),
                          content: Text(isKannada ? 'ಸ್ಥಿತಿ ನವೀಕರಿಸಲಾಗಿದೆ' : 'Updated live status'),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, size: 20, color: AppTheme.brandPrimary),
                    tooltip: isKannada ? 'ನಿರ್ವಾಹಕ ಗೇಟ್‌ವೇ ಮತ್ತು ಸಂಯೋಜನೆಗಳು' : 'Admin Gateway & Settings',
                    onPressed: () => _openAdminSettingsModal(context),
                  ),
                  IconButton(
                    icon: const Icon(Icons.account_circle_outlined, size: 22, color: AppTheme.brandPrimary),
                    tooltip: isKannada ? 'ನಿರ್ವಾಹಕ ಪ್ರೊಫೈಲ್ ಮತ್ತು ಲಾಗ್ ಔಟ್' : 'Admin Profile & Logout',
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
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentTabIndex,
        children: const [
          AdminFleetTab(),
          AdminYoloVisionTab(),
          AdminPredictionTab(),
          AdminDatabaseBackendTab(),
          AdminHardwareDiagnosticsTab(),
          AdminUserManagementTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        onDestinationSelected: (v) => setState(() => _currentTabIndex = v),
        backgroundColor: const Color(0xfff5f6f2),
        indicatorColor: const Color(0xff132c3b).withValues(alpha: 0.12),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.directions_bus_outlined),
            selectedIcon: const Icon(Icons.directions_bus_rounded),
            label: isKannada ? 'ಫ್ಲೀಟ್' : 'Fleet',
          ),
          NavigationDestination(
            icon: const Icon(Icons.videocam_outlined),
            selectedIcon: const Icon(Icons.videocam_rounded),
            label: isKannada ? 'ಕ್ಯಾಮೆರಾ' : 'Camera',
          ),
          NavigationDestination(
            icon: const Icon(Icons.schedule_rounded),
            selectedIcon: const Icon(Icons.schedule),
            label: isKannada ? 'ಮುನ್ಸೂಚನೆ' : 'Forecast',
          ),
          NavigationDestination(
            icon: const Icon(Icons.storage_outlined),
            selectedIcon: const Icon(Icons.storage_rounded),
            label: isKannada ? 'ಸರ್ವರ್' : 'Server',
          ),
          NavigationDestination(
            icon: const Icon(Icons.sensors_outlined),
            selectedIcon: const Icon(Icons.sensors),
            label: isKannada ? 'ಸೆನ್ಸರ್‌ಗಳು' : 'Sensors',
          ),
          NavigationDestination(
            icon: const Icon(Icons.manage_accounts_outlined),
            selectedIcon: const Icon(Icons.manage_accounts),
            label: isKannada ? 'ಬಳಕೆದಾರರು' : 'Users',
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 1: FLEET OPERATIONS COMMAND
// ============================================================================
class AdminFleetTab extends ConsumerWidget {
  const AdminFleetTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fleetOps = ref.watch(fleetOperationsProvider);
    final allUnits = ref.watch(multiModalTransitFleetProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Quick Stat Cards
        Row(
          children: [
            Expanded(
              child: _buildAdminMetricCard(
                'ACTIVE FLEET',
                '${allUnits.length} Units',
                'BMTC, KSRTC, Metro, Train',
                Icons.directions_bus_rounded,
                AppTheme.brandCyan,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildAdminMetricCard(
                'NETWORK LOAD',
                '${fleetOps.networkLoadPercent.toStringAsFixed(1)}%',
                'Average Capacity Ingest',
                Icons.speed_rounded,
                fleetOps.networkLoadPercent > 75 ? AppTheme.statusCrush : AppTheme.statusAvailable,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildAdminMetricCard(
                'REDIRECTED TODAY',
                '${fleetOps.commutersRedirectedToday}',
                'Silk Board Detour Users',
                Icons.alt_route_rounded,
                AppTheme.brandPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildAdminMetricCard(
                'SHADOW BUSES',
                '${fleetOps.dispatchedShadowBuses.length} Active',
                'Standby Relief Units',
                Icons.local_shipping_rounded,
                AppTheme.statusAvailable,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Action: Dispatch Shadow Relief Bus
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SHADOW RELIEF BUS DEPLOYMENT',
                    style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                  ),
                  const Icon(Icons.flash_on_rounded, size: 18, color: AppTheme.brandPrimary),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Automatically injects a high-capacity standby Volvo bus into overcrowded corridors to relieve crush load.',
                style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.send_rounded, size: 14),
                      label: const Text('Deploy Hosur Rd Relief Bus'),
                      onPressed: () {
                        ref.read(fleetOperationsProvider.notifier).deployShadowBus('Hosur Rd Corridor');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppTheme.surfaceCard,
                            content: Text('Dispatched Shadow Bus KA-57-EV-9902 to Silk Board Corridor!'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.campaign_rounded, size: 14),
                      label: const Text('Terminal PIS Broadcast'),
                      onPressed: () {
                        ref.read(fleetOperationsProvider.notifier).broadcastToPis(
                          'PIS ALERT: Boarding commencing for Shadow Relief Bus 356-C at Silk Board Bay 16.',
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppTheme.surfaceCard,
                            content: Text('Broadcasted to all terminal PIS screens!'),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Test Bus & Benchmark Control Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.science_rounded, size: 18, color: AppTheme.brandPrimary),
                      const SizedBox(width: 8),
                      Text(
                        'TEST BUS & PREDICTION BENCHMARK',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'RR_BUS_01',
                      style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Electric Transit Test Unit (KA-01-EQ-9042) • Route 356C (Majestic ↔ Electronic City) • Capacity: 50 seats.',
                style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.psychology_rounded, size: 14),
                      label: const Text('Run Test Prediction (RR_BUS_01)'),
                      onPressed: () async {
                        final client = ref.read(apiClientProvider);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: AppTheme.surfaceCard,
                            content: Text('Executing trained XGBoost prediction on Test Bus RR_BUS_01...'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                        try {
                          final res = await client.predictCrowding(
                            busId: 'RR_BUS_01',
                            routeId: '356C',
                            horizonHours: 4,
                            currentOccupancy: 0.35,
                          );
                          if (context.mounted && res.data is Map) {
                            final d = res.data as Map;
                            final pct = d['predicted_occupancy_percentage'] ?? '--';
                            final st = d['predicted_status'] ?? 'OK';
                            final rec = d['recommendation'] ?? '';
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: AppTheme.surfaceCard,
                                title: Text(
                                  'Test Bus Prediction (RR_BUS_01)',
                                  style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                                ),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Corridor: Route 356C (BETL Express)', style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary)),
                                    const SizedBox(height: 8),
                                    Text('Predicted Load: $pct% ($st)', style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary)),
                                    const SizedBox(height: 4),
                                    Text('Model: ${d['model_version'] ?? 'XGBoost v1.1'}', style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textMuted)),
                                    if (rec.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text('Recommendation: $rec', style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.textPrimary)),
                                    ],
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Close'),
                                  ),
                                ],
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(backgroundColor: AppTheme.statusCrush, content: Text('Prediction test error: $e')),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Live Active Fleet Units
        Text(
          'Live buses (${allUnits.length})',
          style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 8),
        if (allUnits.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDim,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No bus cameras connected yet',
                  style: GoogleFonts.spaceGrotesk(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Open the Camera tab to pick any Bengaluru bus stop and start live bus detection.',
                  style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ...allUnits.map((u) {
          final color = u.occupancyPercentage >= 80 ? AppTheme.statusCrush : (u.occupancyPercentage >= 50 ? AppTheme.statusModerate : AppTheme.statusAvailable);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDim,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderContrast),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: u.primaryColor, borderRadius: BorderRadius.circular(6)),
                  child: Text(u.unitCode, style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.corridorTitle, style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${u.modelName} • Plate: ${u.licenseOrTrainNumber}', style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textMuted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${u.passengerCount}/${u.capacity} Pax', style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
                    Text('${u.occupancyPercentage.toStringAsFixed(0)}% ${u.occupancyStatus}', style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w700, color: color)),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildAdminMetricCard(String label, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderContrast),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.textMuted)),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: GoogleFonts.spaceGrotesk(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text(sub, style: GoogleFonts.dmSans(fontSize: 9.5, color: AppTheme.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Reusable Searchable Picker for all 10,127 Official Bengaluru BMTC Bus Stops
Future<GeoPoint?> _showAdminBengaluruStopPickerSheet(BuildContext context) async {
  String query = '';
  return showModalBottomSheet<GeoPoint>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final results = BengaluruStopsRegistry.searchStops(query, limit: 120);
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.78,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Search Bengaluru stops (${BengaluruStopsRegistry.totalCount})',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18, color: AppTheme.textPrimary),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  TextField(
                    autofocus: true,
                    onChanged: (v) => setModalState(() => query = v),
                    style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search any Bengaluru bus stop name, ID, or BMTC route (e.g. 500-D, Silk Board)...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppTheme.brandPrimary),
                      filled: true,
                      fillColor: AppTheme.surfaceDim,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final stop = results[idx];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.directions_bus_rounded, color: AppTheme.brandPrimary, size: 20),
                          title: Text(
                            stop.name,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${stop.zone} • ${stop.connectedRoutes.length} routes (${stop.connectedRoutes.take(5).join(', ')})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textSecondary),
                          ),
                          onTap: () => Navigator.pop(ctx, stop),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

// ============================================================================
// TAB 2: YOLO26n + BYTETRACK VISION CONTROL CENTER
// ============================================================================
class AdminYoloVisionTab extends ConsumerStatefulWidget {
  const AdminYoloVisionTab({super.key});

  @override
  ConsumerState<AdminYoloVisionTab> createState() => _AdminYoloVisionTabState();
}

class _AdminYoloVisionTabState extends ConsumerState<AdminYoloVisionTab> {
  final TextEditingController _ipCameraController = TextEditingController(text: 'http://192.168.1.100:8080/video');
  String _cameraMode = 'PHONE_BACK'; // 'PHONE_BACK', 'PHONE_FRONT', 'INBUILT', 'EXTERNAL', 'DROIDCAM', 'IP'
  bool _isTestBus = false; // Option for Test Bus RR_BUS_01
  GeoPoint _selectedStop = BmtcTransitStops.majorStops.first;
  String _selectedRoute = BmtcTransitStops.majorStops.first.connectedRoutes.first;
  bool _isProcessing = false;
  Map<String, dynamic>? _lastDetectionResult;
  bool _isBroadcastingGps = false;
  Timer? _gpsTimer;
  String? _gpsStatusText;
  int _gpsPingsSent = 0;

  // Mobile Hardware Camera Controller for Android/iOS phones
  List<CameraDescription> _availableCameras = [];
  CameraController? _cameraController;

  @override
  void initState() {
    super.initState();
    _initMobileCameras();
  }

  Future<void> _initMobileCameras() async {
    try {
      final cams = await availableCameras();
      if (cams.isNotEmpty && mounted) {
        setState(() {
          _availableCameras = cams;
        });
        await _startMobileCamera(0);
      } else {
        setState(() {
          _cameraMode = 'INBUILT';
        });
      }
    } catch (e) {
      debugPrint('[AdminYoloVisionTab] Mobile camera not available / web: $e');
      if (mounted) {
        setState(() {
          _cameraMode = 'INBUILT';
        });
      }
    }
  }

  Future<void> _startMobileCamera(int idx) async {
    if (_availableCameras.isEmpty || idx >= _availableCameras.length) return;
    await _cameraController?.dispose();
    final desc = _availableCameras[idx];
    final ctrl = CameraController(
      desc,
      ResolutionPreset.low,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await ctrl.initialize();
      // Lock exposure, focus and disable flash to eliminate the 250ms AE/AF pause and achieve high 30+ FPS video detection
      try {
        await ctrl.setFlashMode(FlashMode.off);
        await ctrl.setFocusMode(FocusMode.locked);
        await ctrl.setExposureMode(ExposureMode.locked);
      } catch (_) {}
      if (mounted) {
        setState(() {
          _cameraController = ctrl;
          final isFront = desc.lensDirection == CameraLensDirection.front;
          _cameraMode = isFront ? 'PHONE_FRONT' : 'PHONE_BACK';
        });
      }
    } catch (e) {
      debugPrint('[AdminYoloVisionTab] Camera init err: $e');
    }
  }

  Future<String?> _captureMobileFrame() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return null;
    }
    if (_cameraController!.value.isTakingPicture) {
      return null;
    }
    try {
      final xfile = await _cameraController!.takePicture();
      final bytes = await xfile.readAsBytes();
      // Delete temporary frame file from disk immediately to eliminate storage I/O lag
      try {
        await File(xfile.path).delete();
      } catch (_) {}
      return base64Encode(bytes);
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _gpsTimer?.cancel();
    _ipCameraController.dispose();
    super.dispose();
  }

  Future<void> _sendSingleGpsPing() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      final client = ref.read(apiClientProvider);
      final normRoute = _selectedRoute.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
      final speedKmh = pos.speed > 0 ? pos.speed * 3.6 : 0.0;
      final targetBusId = _isTestBus ? 'RR_BUS_01' : 'BMTC_${normRoute}_GPS';
      final targetRoute = _isTestBus ? '356C' : _selectedRoute;
      final res = await client.postBusGps(
        busId: targetBusId,
        routeCode: targetRoute,
        latitude: pos.latitude,
        longitude: pos.longitude,
        speedKmH: speedKmh,
        heading: pos.heading >= 0 ? pos.heading : 0.0,
      );
      if (!mounted) return;
      final liveBus = (res.data is Map && res.data['live_bus'] is Map)
          ? res.data['live_bus'] as Map
          : null;
      setState(() {
        _gpsPingsSent++;
        _gpsStatusText =
            'Live · ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)} · Near ${liveBus?['current_stop'] ?? 'En route'} (${speedKmh.toStringAsFixed(0)} km/h)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gpsStatusText = 'GPS error: $e';
      });
    }
  }

  Future<void> _toggleLiveGpsBroadcast() async {
    if (_isBroadcastingGps) {
      _gpsTimer?.cancel();
      _gpsTimer = null;
      setState(() {
        _isBroadcastingGps = false;
        _gpsStatusText = 'Stopped broadcasting after $_gpsPingsSent live updates.';
      });
      return;
    }

    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      if (!mounted) return;
      setState(() {
        _gpsStatusText = 'Turn on device GPS / Location Services to broadcast live bus coordinates.';
      });
      return;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (!mounted) return;
      setState(() {
        _gpsStatusText = 'Location permission denied. Grant GPS permission to stream live bus location.';
      });
      return;
    }

    setState(() {
      _isBroadcastingGps = true;
      _gpsPingsSent = 0;
      _gpsStatusText = 'Locking onto device GPS for BMTC $_selectedRoute...';
    });

    await _sendSingleGpsPing();
    _gpsTimer = Timer.periodic(const Duration(milliseconds: 600), (_) {
      if (_isBroadcastingGps) {
        _sendSingleGpsPing();
      }
    });
  }

  List<String> _routesForStop(GeoPoint stop) {
    final routes = stop.connectedRoutes
        .where((r) =>
            !r.toLowerCase().contains('metro') &&
            !r.toLowerCase().contains('train') &&
            !r.toLowerCase().contains('ksrtc'))
        .toList();
    return routes.isNotEmpty ? routes : ['356-C'];
  }

  String _getResolvedCamSource() {
    if (_cameraMode == 'PHONE_BACK') {
      return 'Phone Hardware Camera (Rear)';
    } else if (_cameraMode == 'PHONE_FRONT') {
      return 'Phone Hardware Camera (Front)';
    } else if (_cameraMode == 'INBUILT') {
      return 'Laptop Inbuilt Webcam (Device 2)';
    } else if (_cameraMode == 'EXTERNAL') {
      return 'External USB Camera';
    } else if (_cameraMode == 'DROIDCAM') {
      return 'DroidCam Video Stream';
    } else {
      return _ipCameraController.text.trim().isEmpty ? '0' : _ipCameraController.text.trim();
    }
  }

  Future<void> _turnCamera() async {
    if (_availableCameras.isNotEmpty) {
      if (_cameraMode == 'PHONE_BACK') {
        final frontIdx = _availableCameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
        if (frontIdx != -1) {
          await _startMobileCamera(frontIdx);
        } else {
          setState(() => _cameraMode = 'INBUILT');
        }
      } else if (_cameraMode == 'PHONE_FRONT') {
        setState(() => _cameraMode = 'INBUILT');
      } else if (_cameraMode == 'INBUILT') {
        setState(() => _cameraMode = 'EXTERNAL');
      } else if (_cameraMode == 'EXTERNAL') {
        setState(() => _cameraMode = 'DROIDCAM');
      } else if (_cameraMode == 'DROIDCAM') {
        setState(() => _cameraMode = 'IP');
      } else {
        final backIdx = _availableCameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
        await _startMobileCamera(backIdx != -1 ? backIdx : 0);
      }
    } else {
      setState(() {
        if (_cameraMode == 'INBUILT') {
          _cameraMode = 'EXTERNAL';
        } else if (_cameraMode == 'EXTERNAL') {
          _cameraMode = 'DROIDCAM';
        } else if (_cameraMode == 'DROIDCAM') {
          _cameraMode = 'IP';
        } else {
          _cameraMode = 'INBUILT';
        }
      });
    }

    final tracking = ref.read(liveVideoTrackingProvider);
    if (tracking.isTracking) {
      ref.read(liveVideoTrackingProvider.notifier).stopTracking();
      final normRoute = _selectedRoute.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
      final nextSrc = _getResolvedCamSource();
      final targetBusId = _isTestBus ? 'RR_BUS_01' : 'BMTC_${normRoute}_${_selectedStop.id}';
      final targetRoute = _isTestBus ? '356C' : _selectedRoute;
      final targetCap = _isTestBus ? 50 : 55;
      final isMobile = _cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT';
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) {
          ref.read(liveVideoTrackingProvider.notifier).startTracking(
            cameraSource: nextSrc,
            busId: targetBusId,
            routeId: targetRoute,
            stop: _selectedStop,
            capacity: targetCap,
            frameSupplier: isMobile ? _captureMobileFrame : null,
          );
        }
      });
    }
  }

  void _toggleLiveVideoTracking() {
    final tracking = ref.read(liveVideoTrackingProvider);
    final normRoute = _selectedRoute.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
    final camSrc = _getResolvedCamSource();
    final targetBusId = _isTestBus ? 'RR_BUS_01' : 'BMTC_${normRoute}_${_selectedStop.id}';
    final targetRoute = _isTestBus ? '356C' : _selectedRoute;
    final targetCap = _isTestBus ? 50 : 55;
    final isMobile = _cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT';
    if (tracking.isTracking) {
      ref.read(liveVideoTrackingProvider.notifier).stopTracking();
    } else {
      ref.read(liveVideoTrackingProvider.notifier).startTracking(
        cameraSource: camSrc,
        busId: targetBusId,
        routeId: targetRoute,
        stop: _selectedStop,
        capacity: targetCap,
        frameSupplier: isMobile ? _captureMobileFrame : null,
      );
    }
  }

  Future<void> _captureInstantSnapshot() async {
    final normRoute = _selectedRoute.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
    final camSrc = _getResolvedCamSource();
    final targetBusId = _isTestBus ? 'RR_BUS_01' : 'BMTC_${normRoute}_${_selectedStop.id}';
    final targetRoute = _isTestBus ? '356C' : _selectedRoute;
    final targetCap = _isTestBus ? 50 : 55;
    final isMobile = _cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT';
    setState(() => _isProcessing = true);
    final res = await ref.read(liveVideoTrackingProvider.notifier).captureSingleSnapshot(
      cameraSource: camSrc,
      busId: targetBusId,
      routeId: targetRoute,
      stop: _selectedStop,
      capacity: targetCap,
      frameSupplier: isMobile ? _captureMobileFrame : null,
    );
    setState(() {
      _isProcessing = false;
      _lastDetectionResult = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tracking = ref.watch(liveVideoTrackingProvider);
    ref.watch(allBengaluruStopsProvider);
    final totalStops = BengaluruStopsRegistry.totalCount;
    final stopRoutes = _routesForStop(_selectedStop);
    if (!stopRoutes.contains(_selectedRoute)) {
      _selectedRoute = stopRoutes.first;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Vision Header
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.videocam_rounded, color: AppTheme.brandPrimary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live bus camera',
                      style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pick any of Bengaluru\'s $totalStops bus stops and connect a bus camera or webcam to count passengers live and share updates with riders.',
                style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.textSecondary, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Vehicle Target Selector: Corridor Bus vs Test Bus
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'VEHICLE TARGET',
              style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _isTestBus ? AppTheme.brandPrimary.withValues(alpha: 0.15) : AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: _isTestBus ? AppTheme.brandPrimary : AppTheme.borderContrast),
              ),
              child: Text(
                _isTestBus ? 'TARGET: TEST BUS (RR_BUS_01)' : 'TARGET: ROUTE BUS',
                style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: _isTestBus ? AppTheme.brandPrimary : AppTheme.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildCameraModeChip(
                mode: 'CORRIDOR',
                label: 'Corridor Bus',
                icon: Icons.directions_bus_rounded,
                selected: !_isTestBus,
                onTap: () => setState(() => _isTestBus = false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildCameraModeChip(
                mode: 'TEST_BUS',
                label: 'Test Bus (RR_BUS_01)',
                icon: Icons.science_rounded,
                selected: _isTestBus,
                onTap: () => setState(() => _isTestBus = true),
              ),
            ),
          ],
        ),
        if (_isTestBus) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.brandPrimary.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, size: 16, color: AppTheme.brandPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Test Bus Active: Unit RR_BUS_01 · Route 356C · 50 seats · Camera detections tag this benchmark vehicle.',
                    style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Searchable All-Bengaluru Bus Stop Picker
        Text(
          'Bus stop',
          style: GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final picked = await _showAdminBengaluruStopPickerSheet(context);
            if (picked != null) {
              setState(() {
                _selectedStop = picked;
                _selectedRoute = _routesForStop(picked).first;
              });
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.voidCanvas,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.brandPrimary),
            ),
            child: Row(
              children: [
                const Icon(Icons.directions_bus_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedStop.name,
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        '${_selectedStop.zone} • ${_selectedStop.connectedRoutes.length} BMTC routes • Tap to search all $totalStops stops',
                        style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.search_rounded, color: AppTheme.brandPrimary, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Route Serving Selected Stop
        Text(
          'BMTC ROUTE SERVING ${_selectedStop.name.toUpperCase()}',
          style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _selectedRoute,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppTheme.voidCanvas,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          items: stopRoutes
              .map((r) => DropdownMenuItem(
                    value: r,
                    child: Text('Route $r', style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  ))
              .toList(),
          onChanged: (r) {
            if (r != null) setState(() => _selectedRoute = r);
          },
        ),
        const SizedBox(height: 12),

        // Camera Source Selector
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'CAMERA DETECTION SOURCE',
                  style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _turnCamera,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.brandPrimary, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cameraswitch_rounded, size: 12, color: AppTheme.brandPrimary),
                        const SizedBox(width: 4),
                        Text(
                          'TURN CAMERA',
                          style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.brandPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _cameraMode == 'PHONE_BACK'
                    ? 'PHONE REAR CAMERA'
                    : (_cameraMode == 'PHONE_FRONT'
                        ? 'PHONE FRONT CAMERA'
                        : (_cameraMode == 'INBUILT'
                            ? 'PC WEBCAM'
                            : (_cameraMode == 'EXTERNAL'
                                ? 'EXTERNAL CAMERA'
                                : (_cameraMode == 'DROIDCAM' ? 'DROIDCAM (PHONE)' : 'IP STREAM')))),
                style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_availableCameras.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'PHONE_BACK',
                  label: 'Phone Rear Camera',
                  icon: Icons.camera_rear_rounded,
                  selected: _cameraMode == 'PHONE_BACK',
                  onTap: () {
                    final backIdx = _availableCameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
                    _startMobileCamera(backIdx != -1 ? backIdx : 0);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'PHONE_FRONT',
                  label: 'Phone Front Camera',
                  icon: Icons.camera_front_rounded,
                  selected: _cameraMode == 'PHONE_FRONT',
                  onTap: () {
                    final frontIdx = _availableCameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
                    if (frontIdx != -1) _startMobileCamera(frontIdx);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'INBUILT',
                  label: 'PC Inbuilt Webcam',
                  icon: Icons.laptop_chromebook_rounded,
                  selected: _cameraMode == 'INBUILT',
                  onTap: () => setState(() => _cameraMode = 'INBUILT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'IP',
                  label: 'IP Bus Stream',
                  icon: Icons.cell_tower_rounded,
                  selected: _cameraMode == 'IP',
                  onTap: () => setState(() => _cameraMode = 'IP'),
                ),
              ),
            ],
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'INBUILT',
                  label: 'Inbuilt Webcam',
                  icon: Icons.laptop_chromebook_rounded,
                  selected: _cameraMode == 'INBUILT',
                  onTap: () => setState(() => _cameraMode = 'INBUILT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'EXTERNAL',
                  label: 'External Camera',
                  icon: Icons.videocam_rounded,
                  selected: _cameraMode == 'EXTERNAL',
                  onTap: () => setState(() => _cameraMode = 'EXTERNAL'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'DROIDCAM',
                  label: 'DroidCam Option',
                  icon: Icons.phone_android_rounded,
                  selected: _cameraMode == 'DROIDCAM',
                  onTap: () => setState(() => _cameraMode = 'DROIDCAM'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildCameraModeChip(
                  mode: 'IP',
                  label: 'IP Bus Stream',
                  icon: Icons.cell_tower_rounded,
                  selected: _cameraMode == 'IP',
                  onTap: () => setState(() => _cameraMode = 'IP'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (_cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _cameraMode == 'PHONE_BACK'
                            ? 'Phone Hardware Camera (Rear / Back)'
                            : 'Phone Hardware Camera (Front / Selfie)',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Streams live video directly from your mobile phone\'s physical camera to YOLO26n & ByteTrack with zero server webcam redirection.',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (_cameraMode == 'INBUILT')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Inbuilt Laptop Hardware Camera (Device 2)',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Streams live video from your laptop\'s built-in webcam. If video is black, slide open the physical camera privacy shutter above your screen.',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (_cameraMode == 'EXTERNAL')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
            ),
            child: Row(
              children: [
                const Icon(Icons.videocam_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'External USB Camera Option (Device 3/4)',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Streams live video from an external USB camera. Distinct from internal laptop webcam.',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (_cameraMode == 'DROIDCAM')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(Icons.phone_android_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DroidCam Phone Camera Option (Device 1)',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        'Connects to your phone running the DroidCam app over USB or Wi-Fi. Start DroidCam on your phone to transmit live video.',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          TextField(
            controller: _ipCameraController,
            style: GoogleFonts.jetBrainsMono(fontSize: 12, color: AppTheme.textPrimary),
            decoration: InputDecoration(
              hintText: 'http://192.168.X.X:8080/video or rtsp://...',
              prefixIcon: const Icon(Icons.cell_tower_rounded, size: 18, color: AppTheme.brandPrimary),
              filled: true,
              fillColor: AppTheme.voidCanvas,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppTheme.borderContrast)),
            ),
          ),
        const SizedBox(height: 12),

        // Action Controls: Live Video Tracking & Real-Time Passenger Counting
        Column(
          children: [
            // PRIMARY ACTION: Live Video Tracking (continuous streaming & counting)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: tracking.isTracking
                    ? const Icon(Icons.stop_circle_rounded, size: 22, color: Colors.white)
                    : (tracking.isProcessing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.videocam_rounded, size: 22)),
                label: Text(
                  tracking.isTracking
                      ? 'STOP LIVE VIDEO (STREAMING AT ${tracking.fps.toStringAsFixed(1)} FPS)'
                      : (tracking.isProcessing
                          ? 'STARTING LIVE VIDEO DETECTION...'
                          : 'START LIVE VIDEO DETECTION (YOLO26n)'),
                  style: GoogleFonts.spaceGrotesk(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.3),
                ),
                onPressed: _toggleLiveVideoTracking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: tracking.isTracking ? AppTheme.statusCrush : AppTheme.brandPrimary,
                  foregroundColor: AppTheme.textInverse,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // SECONDARY CONTROLS: Turn Camera & Snapshot Freeze Frame
            Row(
              children: [
                Expanded(
                  flex: 1,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.cameraswitch_rounded, size: 18),
                    label: Text(
                      'TURN CAMERA',
                      style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    onPressed: _turnCamera,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.brandPrimary,
                      side: const BorderSide(color: AppTheme.brandPrimary, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: OutlinedButton.icon(
                    icon: _isProcessing && !tracking.isTracking
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.brandPrimary))
                        : const Icon(Icons.camera_alt_rounded, size: 18, color: AppTheme.brandPrimary),
                    label: Text(
                      _isProcessing && !tracking.isTracking ? 'CAPTURING...' : 'SNAPSHOT (FREEZE)',
                      style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                    ),
                    onPressed: _isProcessing || tracking.isProcessing ? null : _captureInstantSnapshot,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.brandPrimary,
                      side: const BorderSide(color: AppTheme.borderContrast, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Live Bus GPS Broadcaster Card (Streams real device GPS to Passenger Map every 3s)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _isBroadcastingGps ? AppTheme.brandPrimary : AppTheme.borderSubtle,
              width: _isBroadcastingGps ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _isBroadcastingGps ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
                    size: 18,
                    color: _isBroadcastingGps ? AppTheme.statusAvailable : AppTheme.brandPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live bus GPS broadcast',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (_isBroadcastingGps)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.statusAvailable.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'LIVE · $_gpsPingsSent',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.statusAvailable,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Share this phone\'s real GPS every 3s for BMTC $_selectedRoute so riders can watch the bus move live on the map.',
                style: GoogleFonts.dmSans(fontSize: 12.5, color: AppTheme.textSecondary, height: 1.4),
              ),
              if (_gpsStatusText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _gpsStatusText!,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 11,
                    color: _isBroadcastingGps ? AppTheme.textPrimary : AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _toggleLiveGpsBroadcast,
                  icon: Icon(
                    _isBroadcastingGps ? Icons.stop_rounded : Icons.my_location_rounded,
                    size: 16,
                    color: _isBroadcastingGps ? AppTheme.statusCrush : AppTheme.brandPrimary,
                  ),
                  label: Text(
                    _isBroadcastingGps
                        ? 'Stop live GPS for $_selectedRoute'
                        : 'Start live GPS for $_selectedRoute',
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _isBroadcastingGps ? AppTheme.statusCrush : AppTheme.brandPrimary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: _isBroadcastingGps ? AppTheme.statusCrush : AppTheme.brandPrimary,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Live Video Viewport Placeholder when idle
        if (!tracking.isTracking && tracking.framesProcessed == 0 && _lastDetectionResult == null) ...[
          if ((_cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT') &&
              _cameraController != null &&
              _cameraController!.value.isInitialized) ...[
            Container(
              height: 250,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.brandPrimary, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: CameraPreview(_cameraController!),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.brandPrimary),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.videocam_rounded, color: AppTheme.brandPrimary, size: 14),
                            const SizedBox(width: 5),
                            Text(
                              _cameraMode == 'PHONE_BACK' ? 'PHONE REAR CAMERA READY' : 'PHONE FRONT CAMERA READY',
                              style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Tap "START LIVE VIDEO DETECTION (YOLO26n)" to stream live video from this phone',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(fontSize: 11, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                children: [
                  const Icon(Icons.videocam_outlined, size: 36, color: AppTheme.brandPrimary),
                  const SizedBox(height: 10),
                  Text(
                    'Live Video Camera Ready',
                    style: GoogleFonts.spaceGrotesk(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap "START LIVE VIDEO DETECTION (YOLO26n)" to stream live video, track passengers continuously, and forecast crowd demand.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ],

        // Live Video Tracking & ML Forecast Console (100% Real YOLO26n + ByteTrack + BMTC XGBoost)
        if (tracking.framesProcessed > 0 || tracking.isTracking || _lastDetectionResult != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (tracking.error != null && !tracking.isTracking)
                    ? AppTheme.statusCrush
                    : AppTheme.brandPrimary,
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tracking.isTracking ? 'LIVE VIDEO TRACKING HUD' : 'YOLO DETECTION & ML FORECAST',
                      style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: (tracking.isTracking ? AppTheme.brandPrimary : AppTheme.statusAvailable).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        tracking.isTracking
                            ? '● STREAMING (${tracking.fps.toStringAsFixed(1)} FPS)'
                            : 'FRAME #${tracking.framesProcessed}',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: tracking.isTracking ? AppTheme.brandPrimary : AppTheme.statusAvailable,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Route: BMTC $_selectedRoute · Stop: ${_selectedStop.name.split('(').first.trim()}',
                  style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Detected Headcount: ${tracking.passengerCount} / ${tracking.capacity} pax (${tracking.occupancyPercentage.toStringAsFixed(1)}% ${tracking.occupancyStatus})',
                  style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Active Track IDs: ${tracking.activeTrackIds.isEmpty ? 'None' : tracking.activeTrackIds.join(', ')}',
                  style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Measured Inference: ${tracking.lastInferenceMs.toStringAsFixed(1)} ms · Real Camera: ${tracking.cameraSource.toUpperCase()}',
                  style: GoogleFonts.jetBrainsMono(fontSize: 10, color: AppTheme.textPrimary),
                ),

                // Live Camera Frame with YOLO26n Bounding Boxes & ByteTrack IDs
                if (tracking.annotatedImageBase64 != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          color: AppTheme.brandPrimary,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'LIVE CAMERA · REAL YOLO26n BOUNDING BOXES & BYTETRACK IDs',
                                style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                              InkWell(
                                onTap: _turnCamera,
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.cameraswitch_rounded, color: Colors.white, size: 12),
                                      const SizedBox(width: 4),
                                      Text('TURN CAM', style: GoogleFonts.spaceGrotesk(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Image.memory(
                          base64Decode(tracking.annotatedImageBase64!.split(',').last),
                          fit: BoxFit.contain,
                          width: double.infinity,
                          gaplessPlayback: true,
                        ),
                      ],
                    ),
                  ),
                ] else if ((_cameraMode == 'PHONE_BACK' || _cameraMode == 'PHONE_FRONT') &&
                    _cameraController != null &&
                    _cameraController!.value.isInitialized) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 240,
                      width: double.infinity,
                      color: Colors.black,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: CameraPreview(_cameraController!),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppTheme.brandPrimary),
                              ),
                              child: Text(
                                'ANALYZING LIVE FEED (YOLO26n)...',
                                style: GoogleFonts.jetBrainsMono(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.brandPrimary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Real-Time 4-Hour BMTC ML Crowd Forecast Card
                if (tracking.hourlyForecast.isNotEmpty || tracking.aiPredictedOccupancy != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDim,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderContrast),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '4-HOUR BMTC ML CROWD FORECAST',
                              style: GoogleFonts.spaceGrotesk(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                            ),
                            Text(
                              tracking.aiModelLabel,
                              style: GoogleFonts.jetBrainsMono(fontSize: 9.5, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Projected Occupancy: ${tracking.aiPredictedOccupancy?.toStringAsFixed(1) ?? '--'}% (${tracking.aiPredictedStatus ?? 'NORMAL'}) · Confidence: ${tracking.confidence != null ? '${(tracking.confidence! * 100).toStringAsFixed(1)}%' : '--'}',
                          style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                        ),
                        if (tracking.recommendation != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            tracking.recommendation!,
                            style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                          ),
                        ],
                        if (tracking.hourlyForecast.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: tracking.hourlyForecast.map((pt) {
                                final hour = pt['target_hour'] ?? 0;
                                final pct = (pt['predicted_occupancy_percentage'] as num?)?.toDouble() ?? 0.0;
                                final status = pt['status']?.toString() ?? 'LOW';
                                return Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.voidCanvas,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.borderSubtle),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        '+${hour}h',
                                        style: GoogleFonts.spaceGrotesk(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${pct.toStringAsFixed(0)}%',
                                        style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                                      ),
                                      Text(
                                        status,
                                        style: GoogleFonts.jetBrainsMono(fontSize: 9, color: AppTheme.textSecondary),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                if (tracking.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tracking.error!,
                    style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.statusCrush),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCameraModeChip({
    required String mode,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.brandPrimary.withValues(alpha: 0.12) : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppTheme.brandPrimary : AppTheme.borderSubtle,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: selected ? AppTheme.brandPrimary : AppTheme.textSecondary),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppTheme.brandPrimary : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 3: AI ML PREDICTION & MODEL COMPARISON
// ============================================================================
class AdminPredictionTab extends ConsumerStatefulWidget {
  const AdminPredictionTab({super.key});

  @override
  ConsumerState<AdminPredictionTab> createState() => _AdminPredictionTabState();
}

class _AdminPredictionTabState extends ConsumerState<AdminPredictionTab> {
  GeoPoint _selectedStop = BmtcTransitStops.majorStops.first;
  String _selectedCorridor = BmtcTransitStops.majorStops.first.connectedRoutes.first;
  final int _horizonHours = 4;
  bool _isLoading = false;
  Map<String, dynamic>? _predictionResult;
  bool _isTestBus = false;
  double _testOccupancy = 0.35;

  List<String> _routesForStop(GeoPoint stop) {
    final routes = stop.connectedRoutes
        .where((r) =>
            !r.toLowerCase().contains('metro') &&
            !r.toLowerCase().contains('train') &&
            !r.toLowerCase().contains('ksrtc'))
        .toList();
    return routes.isNotEmpty ? routes : ['356-C'];
  }

  Future<void> _fetchPrediction({double? testOccupancy, String? targetBusId, String? targetRouteId}) async {
    setState(() => _isLoading = true);
    try {
      final client = ref.read(apiClientProvider);
      final normRoute = targetRouteId ?? (_isTestBus ? '356C' : _selectedCorridor.replaceAll('-', '').replaceAll(' ', '').toUpperCase());
      final busId = targetBusId ?? (_isTestBus ? 'RR_BUS_01' : 'BMTC_${normRoute}_${_selectedStop.id}');
      final res = await client.predictCrowding(
        busId: busId,
        routeId: normRoute,
        horizonHours: _horizonHours,
        currentOccupancy: testOccupancy,
      );
      setState(() {
        _predictionResult = res.data as Map<String, dynamic>;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _predictionResult = {
          'error': 'Backend /predict unreachable: $e. Zero fabricated forecast returned.',
        };
      });
    }
  }

  Widget _buildPredictionModeChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.brandPrimary.withValues(alpha: 0.12) : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppTheme.brandPrimary : AppTheme.borderSubtle,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? AppTheme.brandPrimary : AppTheme.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppTheme.brandPrimary : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScenarioBtn(String label, double occ) {
    final isSelected = (_testOccupancy - occ).abs() < 0.01;
    return InkWell(
      onTap: () {
        setState(() => _testOccupancy = occ);
        _fetchPrediction(
          testOccupancy: occ,
          targetBusId: _isTestBus ? 'RR_BUS_01' : null,
          targetRouteId: _isTestBus ? '356C' : null,
        );
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.brandPrimary : AppTheme.voidCanvas,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isSelected ? AppTheme.brandPrimary : AppTheme.borderSubtle),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppTheme.textInverse : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tracking = ref.watch(liveVideoTrackingProvider);
    ref.watch(allBengaluruStopsProvider);
    final totalStops = BengaluruStopsRegistry.totalCount;
    final stopRoutes = _routesForStop(_selectedStop);
    if (!stopRoutes.contains(_selectedCorridor)) {
      _selectedCorridor = stopRoutes.first;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ML Engine Header
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.psychology_rounded, color: AppTheme.brandPrimary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Crowd forecast',
                      style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Choose any bus stop in Bengaluru and a route to see the expected crowd level from the trained BMTC model.',
                style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.textSecondary, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (tracking.framesProcessed > 0 || tracking.isTracking) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.brandPrimary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.brandPrimary),
            ),
            child: Row(
              children: [
                const Icon(Icons.sensors_rounded, size: 16, color: AppTheme.brandPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Live Camera Sync: ${tracking.passengerCount} onboard (${tracking.occupancyPercentage.toStringAsFixed(1)}% ${tracking.occupancyStatus})',
                    style: GoogleFonts.spaceGrotesk(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.brandPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Target Vehicle Option: Live Route Bus vs Test Bus (RR_BUS_01)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PREDICTION TARGET VEHICLE',
              style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _isTestBus ? AppTheme.brandPrimary.withValues(alpha: 0.15) : AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: _isTestBus ? AppTheme.brandPrimary : AppTheme.borderContrast),
              ),
              child: Text(
                _isTestBus ? 'TARGET: TEST BUS (RR_BUS_01)' : 'TARGET: ROUTE BUS',
                style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: _isTestBus ? AppTheme.brandPrimary : AppTheme.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildPredictionModeChip(
                label: 'Corridor Bus',
                icon: Icons.directions_bus_rounded,
                selected: !_isTestBus,
                onTap: () => setState(() => _isTestBus = false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildPredictionModeChip(
                label: 'Test Bus (RR_BUS_01)',
                icon: Icons.science_rounded,
                selected: _isTestBus,
                onTap: () => setState(() => _isTestBus = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dedicated Test Predictions Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.psychology_rounded, size: 18, color: AppTheme.brandPrimary),
                      const SizedBox(width: 8),
                      Text(
                        'TEST PREDICTIONS BENCHMARK',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'XGBOOST ML',
                      style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Test how the trained BMTC model predicts crowding on ${_isTestBus ? 'Test Bus RR_BUS_01' : 'Route $_selectedCorridor'} across standard load scenarios:',
                style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildScenarioBtn('Low (20%)', 0.20),
                  _buildScenarioBtn('Moderate (55%)', 0.55),
                  _buildScenarioBtn('Peak (85%)', 0.85),
                  _buildScenarioBtn('Crush (110%)', 1.10),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => _fetchPrediction(
                    testOccupancy: _testOccupancy,
                    targetBusId: _isTestBus ? 'RR_BUS_01' : null,
                    targetRouteId: _isTestBus ? '356C' : null,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: Text(
                    _isLoading ? 'Running ML Inference...' : 'TEST PREDICTIONS (BENCHMARK)',
                    style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.brandPrimary,
                    foregroundColor: AppTheme.textInverse,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        InkWell(
          onTap: () async {
            final picked = await _showAdminBengaluruStopPickerSheet(context);
            if (picked != null) {
              setState(() {
                _selectedStop = picked;
                _selectedCorridor = _routesForStop(picked).first;
              });
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.voidCanvas,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.brandPrimary),
            ),
            child: Row(
              children: [
                const Icon(Icons.directions_bus_rounded, color: AppTheme.brandPrimary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedStop.name,
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                      ),
                      Text(
                        '${_selectedStop.zone} • ${_selectedStop.connectedRoutes.length} routes • Tap to search all $totalStops stops',
                        style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.search_rounded, color: AppTheme.brandPrimary, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Route Predictor Query
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _selectedCorridor,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Route at ${_selectedStop.name.split('(').first.trim()}',
                  filled: true,
                  fillColor: AppTheme.voidCanvas,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: stopRoutes
                    .map((r) => DropdownMenuItem(value: r, child: Text('BMTC Route $r')))
                    .toList(),
                onChanged: (v) => setState(() => _selectedCorridor = v!),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _isLoading ? null : _fetchPrediction,
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandPrimary, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
              child: Text(_isLoading ? '...' : 'Run Predict'),
            ),
          ],
        ),

        if (_predictionResult != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDim,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _predictionResult!['error'] != null
                    ? AppTheme.statusCrush
                    : AppTheme.brandPrimary,
              ),
            ),
            child: _predictionResult!['error'] != null
                ? Text(
                    _predictionResult!['error'].toString(),
                    style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.statusCrush, fontWeight: FontWeight.w600),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LIVE ML FORECAST: ${_predictionResult!['predicted_occupancy_percentage'] ?? '--'}% (${_predictionResult!['predicted_status'] ?? 'UNKNOWN'})',
                        style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Model: ${_predictionResult!['model_version'] ?? 'Unknown'} • Confidence: ${_predictionResult!['confidence'] != null ? '${((_predictionResult!['confidence'] as num) * 100).toStringAsFixed(1)}%' : '--'}',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      if (_predictionResult!['recommendation'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _predictionResult!['recommendation'].toString(),
                          style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textPrimary),
                        ),
                      ],
                      if (_predictionResult!['hourly_forecast'] is List && (_predictionResult!['hourly_forecast'] as List).isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'HOURLY DEMAND TIMELINE (4-HOUR HORIZON)',
                          style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: (_predictionResult!['hourly_forecast'] as List).map<Widget>((pt) {
                            final hr = pt['target_hour'] ?? 0;
                            final pct = (pt['predicted_occupancy_percentage'] as num?)?.toDouble() ?? 0.0;
                            final st = pt['status'] ?? 'LOW';
                            final color = pct >= 80.0
                                ? AppTheme.statusCrush
                                : (pct >= 50.0 ? AppTheme.statusModerate : AppTheme.brandPrimary);
                            return Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.voidCanvas,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: color.withValues(alpha: 0.5)),
                                ),
                                child: Column(
                                  children: [
                                    Text('+$hr hr', style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppTheme.textMuted)),
                                    const SizedBox(height: 2),
                                    Text('${pct.toStringAsFixed(0)}%', style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
                                    Text(st.toString().split('.').last, style: GoogleFonts.dmSans(fontSize: 8.5, color: color), maxLines: 1),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}

// ============================================================================
// TAB 4: DATABASE & BACKEND SERVER CONSOLE
// ============================================================================
class AdminDatabaseBackendTab extends ConsumerStatefulWidget {
  const AdminDatabaseBackendTab({super.key});

  @override
  ConsumerState<AdminDatabaseBackendTab> createState() => _AdminDatabaseBackendTabState();
}

class _AdminDatabaseBackendTabState extends ConsumerState<AdminDatabaseBackendTab> {
  late TextEditingController _urlController;
  bool _isTesting = false;
  bool? _testSuccess;
  String? _testMessage;

  bool _isProbing = false;
  Map<String, String>? _probedStatuses;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: ref.read(baseUrlConfigProvider));
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) {
      setState(() {
        _testSuccess = false;
        _testMessage = 'Please enter a valid URL';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testSuccess = null;
      _testMessage = null;
    });

    final sw = Stopwatch()..start();
    try {
      final cleanUrl = rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );
      final res = await dio.get('$cleanUrl/health');
      sw.stop();

      if (res.statusCode == 200) {
        final data = res.data;
        final dev = data is Map ? (data['services']?['model_device'] ?? 'API Ready') : 'API Ready';
        final uptime = data is Map ? (data['uptime_seconds']?.toString() ?? '') : '';
        setState(() {
          _isTesting = false;
          _testSuccess = true;
          _testMessage = '200 OK • Device: $dev • Latency: ${sw.elapsedMilliseconds}ms${uptime.isNotEmpty ? ' • Up: ${uptime}s' : ''}';
        });
      } else {
        setState(() {
          _isTesting = false;
          _testSuccess = false;
          _testMessage = 'HTTP ${res.statusCode}: ${res.statusMessage}';
        });
      }
    } catch (e) {
      sw.stop();
      String errStr = e.toString();
      if (e is DioException) {
        if (e.type == DioExceptionType.connectionTimeout) {
          errStr = 'Connection timed out (3s). Verify phone & PC are on Wi-Fi subnet 10.99.158.x';
        } else if (e.type == DioExceptionType.connectionError) {
          errStr = 'Connection refused. Ensure backend daemon is running on port 8000.';
        } else {
          errStr = e.message ?? e.toString();
        }
      }
      setState(() {
        _isTesting = false;
        _testSuccess = false;
        _testMessage = errStr;
      });
    }
  }

  Future<void> _saveAndConnect() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) return;

    final cleanUrl = rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
    await ref.read(serverConfigProvider.notifier).setBaseUrl(cleanUrl);
    await ref.read(baseUrlConfigProvider.notifier).setUrl(cleanUrl);

    // Refresh all transit providers immediately
    ref.invalidate(backendHealthProvider);
    ref.invalidate(fleetStatusProvider);
    ref.invalidate(routesProvider);
    ref.invalidate(fleetOperationsProvider);

    if (mounted) {
      final isKannada = ref.read(kannadaModeProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.surfaceCard,
          content: Text(
            isKannada
                ? 'ಗೇಟ್‌ವೇ ಬದಲಾಯಿಸಲಾಗಿದೆ: $cleanUrl. ಮರುಸಂಪರ್ಕಿಸಲಾಗುತ್ತಿದೆ...'
                : 'Gateway updated to $cleanUrl. Reconnecting live telemetry...',
            style: const TextStyle(color: AppTheme.textPrimary),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      _testConnection();
    }
  }

  Future<void> _probeAllEndpoints() async {
    final baseUrl = ref.read(baseUrlConfigProvider);
    setState(() {
      _isProbing = true;
      _probedStatuses = {};
    });

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 2),
        receiveTimeout: const Duration(seconds: 2),
      ),
    );

    final endpoints = [
      '/health',
      '/bus-status',
      '/routes',
      '/analytics/summary',
      '/sensors/status',
    ];

    final results = <String, String>{};
    for (final ep in endpoints) {
      final sw = Stopwatch()..start();
      try {
        final res = await dio.get('$baseUrl$ep');
        sw.stop();
        results[ep] = '${res.statusCode} OK (${sw.elapsedMilliseconds}ms)';
      } catch (e) {
        sw.stop();
        results[ep] = 'OFFLINE';
      }
    }

    if (mounted) {
      setState(() {
        _isProbing = false;
        _probedStatuses = results;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final baseUrl = ref.watch(baseUrlConfigProvider);
    final isOnlineAsync = ref.watch(backendHealthProvider);
    final fleetAsync = ref.watch(fleetStatusProvider);
    final routesAsync = ref.watch(routesProvider);
    final lastSync = ref.watch(lastSyncTimeProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. BACKEND GATEWAY CONFIGURATION CARD
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.router_rounded, size: 18, color: AppTheme.brandPrimary),
                      const SizedBox(width: 8),
                      Text(
                        isKannada ? 'ಬ್ಯಾಕೆಂಡ್ ಗೇಟ್‌ವೇ ಕಾನ್ಫಿಗರೇಶನ್' : 'BACKEND GATEWAY CONFIGURATION',
                        style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                      ),
                    ],
                  ),
                  isOnlineAsync.when(
                    data: (online) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (online ? AppTheme.statusAvailable : AppTheme.statusCrush).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: online ? AppTheme.statusAvailable : AppTheme.statusCrush,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            online ? (isKannada ? 'ಆನ್‌ಲೈನ್ (200 OK)' : 'ONLINE (200 OK)') : (isKannada ? 'ಆಫ್‌ಲೈನ್' : 'OFFLINE'),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: online ? AppTheme.statusAvailable : AppTheme.statusCrush,
                            ),
                          ),
                        ],
                      ),
                    ),
                    loading: () => const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.brandPrimary),
                    ),
                    error: (_, __) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: AppTheme.statusCrush.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)),
                      child: Text(isKannada ? 'ಆಫ್‌ಲೈನ್' : 'OFFLINE', style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.statusCrush)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isKannada
                    ? 'ಫಾಸ್ಟ್‌ಎಪಿಐ ಬ್ಯಾಕೆಂಡ್ ವಿಳಾಸವನ್ನು ಹೊಂದಿಸಿ (ಲ್ಯಾಪ್‌ಟಾಪ್ Wi-Fi IP). ಇದು ಎಲ್ಲ ಕ್ಯಾಮೆರಾ, ಸೆನ್ಸರ್, ಮುನ್ಸೂಚನೆ ಕರೆಗಳಿಗೆ ಅನ್ವಯಿಸುತ್ತದೆ.'
                    : 'Configure the FastAPI backend address (laptop Wi-Fi IP). Powers all camera detection, ToF sensors, and prediction APIs.',
                style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urlController,
                style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                decoration: InputDecoration(
                  labelText: isKannada ? 'ಬ್ಯಾಕೆಂಡ್ URL' : 'Backend URL',
                  labelStyle: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textMuted),
                  hintText: 'http://10.99.158.191:8000',
                  prefixIcon: const Icon(Icons.dns_rounded, size: 18, color: AppTheme.brandPrimary),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    onPressed: () => _urlController.clear(),
                  ),
                  filled: true,
                  fillColor: AppTheme.surfaceHigh,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderSubtle)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderSubtle)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.brandPrimary, width: 1.5)),
                ),
              ),
              const SizedBox(height: 8),
              // Preset Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      isKannada ? 'ಪೂರ್ವನಿಯೋಜನೆಗಳು:' : 'Presets:',
                      style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      label: Text('10.99.158.191 (Wi-Fi)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                      padding: EdgeInsets.zero,
                      backgroundColor: AppTheme.surfaceHigh,
                      onPressed: () {
                        _urlController.text = 'http://10.99.158.191:8000';
                        _testConnection();
                      },
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      label: Text('10.0.2.2 (Emulator)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                      padding: EdgeInsets.zero,
                      backgroundColor: AppTheme.surfaceHigh,
                      onPressed: () {
                        _urlController.text = 'http://10.0.2.2:8000';
                        _testConnection();
                      },
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      label: Text('127.0.0.1 (Localhost)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                      padding: EdgeInsets.zero,
                      backgroundColor: AppTheme.surfaceHigh,
                      onPressed: () {
                        _urlController.text = 'http://127.0.0.1:8000';
                        _testConnection();
                      },
                    ),
                  ],
                ),
              ),
              if (_testMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: (_testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: (_testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _testSuccess == true ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                        size: 16,
                        color: _testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _testMessage!,
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: _isTesting
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.network_check_rounded, size: 14),
                      label: Text(isKannada ? 'ಸಂಪರ್ಕ ಪರೀಕ್ಷಿಸಿ' : 'Test Connection'),
                      onPressed: _isTesting ? null : _testConnection,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        side: const BorderSide(color: AppTheme.brandPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.cloud_done_rounded, size: 14),
                      label: Text(isKannada ? 'ಉಳಿಸಿ & ಸಂಪರ್ಕಿಸಿ' : 'Save & Connect'),
                      onPressed: _saveAndConnect,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
              if (lastSync != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${isKannada ? 'ಕೊನೆಯ ಯಶಸ್ವಿ ಸಿಂಕ್' : 'Last successful backend sync'}: ${lastSync.toLocal().toString().split('.').first}',
                  style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textMuted),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. DYNAMIC DATABASE & REGISTRY STATE
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderContrast),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKannada ? 'ಡೇಟಾಬೇಸ್ ಮತ್ತು ಟೆಲಿಮೆಟ್ರಿ ರಿಜಿಸ್ಟ್ರಿ' : 'SQLITE DATABASE & TELEMETRY REGISTRY',
                    style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                  ),
                  const Icon(Icons.storage_rounded, size: 18, color: AppTheme.brandPrimary),
                ],
              ),
              const SizedBox(height: 8),
              _buildDbRow(
                isKannada ? 'ಸಕ್ರಿಯ ವಾಹನಗಳು (ಬಸ್‌ಗಳು)' : 'buses (Active Transit Fleet)',
                fleetAsync.when(
                  data: (f) => '${f.length} ${isKannada ? 'ರೆಕಾರ್ಡ್‌ಗಳು (ಲೈವ್)' : 'Live Records'}',
                  loading: () => isKannada ? 'ಲೋಡ್ ಆಗುತ್ತಿದೆ...' : 'Loading...',
                  error: (_, __) => isKannada ? 'ಲಭ್ಯವಿಲ್ಲ' : 'Unavailable',
                ),
              ),
              _buildDbRow(
                isKannada ? 'ಮಾರ್ಗಗಳು (ಅಧಿಕೃತ ಕಾರಿಡಾರ್‌ಗಳು)' : 'routes (Arterial Corridors)',
                routesAsync.when(
                  data: (r) => '${r.length} ${isKannada ? 'ಕಾರಿಡಾರ್‌ಗಳು' : 'Corridors'}',
                  loading: () => isKannada ? 'ಲೋಡ್ ಆಗುತ್ತಿದೆ...' : 'Loading...',
                  error: (_, __) => isKannada ? 'ಲಭ್ಯವಿಲ್ಲ' : 'Unavailable',
                ),
              ),
              _buildDbRow(
                isKannada ? 'ಡೇಟಾಬೇಸ್ ಎಂಜಿನ್' : 'Database Engine',
                'SQLite 3 (route_riot.db)',
              ),
              _buildDbRow(
                isKannada ? 'ಕನೆಕ್ಷನ್ ಪ್ರೋಟೋಕಾಲ್' : 'Connection Protocol',
                'SQLAlchemy ORM + REST',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.cleaning_services_rounded, size: 14),
                      label: Text(isKannada ? 'ಕ್ಯಾಶ್ ತೆರವುಗೊಳಿಸಿ' : 'Flush Local Cache'),
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.remove('route_riot_cached_fleet_v1');
                        await prefs.remove('route_riot_cached_routes_v1');
                        ref.invalidate(fleetStatusProvider);
                        ref.invalidate(routesProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(isKannada ? 'ಸ್ಥಳೀಯ ಕ್ಯಾಶ್ ತೆರವುಗೊಳಿಸಲಾಗಿದೆ.' : 'Local offline cache cleared.')),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 9)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 14),
                      label: Text(isKannada ? 'ಮರು-ಸಿಂಕ್ ಮಾಡಿ' : 'Force Re-sync'),
                      onPressed: () {
                        ref.invalidate(fleetStatusProvider);
                        ref.invalidate(backendHealthProvider);
                        ref.invalidate(routesProvider);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(isKannada ? 'ಲೈವ್ ಡೇಟಾಬೇಸ್ ಸಿಂಕ್ ಪ್ರಕ್ರಿಯೆ ಪ್ರಾರಂಭಿಸಲಾಗಿದೆ...' : 'Live database sync triggered...')),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. FASTAPI REST ENDPOINTS LIVE PROBE CARD
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderContrast),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isKannada ? 'ಫಾಸ್ಟ್‌ಎಪಿಐ REST ಎಂಡ್‌ಪಾಯಿಂಟ್‌ಗಳು' : 'FASTAPI REST ENDPOINTS ($baseUrl)',
                      style: GoogleFonts.spaceGrotesk(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                    ),
                  ),
                  IconButton(
                    icon: _isProbing
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_ping_rounded, size: 18, color: AppTheme.brandPrimary),
                    tooltip: isKannada ? 'ಎಂಡ್‌ಪಾಯಿಂಟ್‌ಗಳನ್ನು ಪರೀಕ್ಷಿಸಿ' : 'Probe Endpoints',
                    onPressed: _isProbing ? null : _probeAllEndpoints,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _buildApiRouteRow(
                'GET /health',
                'System health & uptime check',
                _probedStatuses?['/health'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PROBE NEEDED'),
                _statusColor(_probedStatuses?['/health'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PENDING')),
              ),
              _buildApiRouteRow(
                'GET /bus-status',
                'Fleet real-time occupancy status',
                _probedStatuses?['/bus-status'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PROBE NEEDED'),
                _statusColor(_probedStatuses?['/bus-status'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PENDING')),
              ),
              _buildApiRouteRow(
                'GET /routes',
                'Official BMTC corridor registry',
                _probedStatuses?['/routes'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PROBE NEEDED'),
                _statusColor(_probedStatuses?['/routes'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PENDING')),
              ),
              _buildApiRouteRow(
                'GET /analytics/summary',
                'Depot crowd intelligence metrics',
                _probedStatuses?['/analytics/summary'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PROBE NEEDED'),
                _statusColor(_probedStatuses?['/analytics/summary'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PENDING')),
              ),
              _buildApiRouteRow(
                'GET /sensors/status',
                'Hardware edge gateway status',
                _probedStatuses?['/sensors/status'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PROBE NEEDED'),
                _statusColor(_probedStatuses?['/sensors/status'] ?? (isOnlineAsync.valueOrNull == true ? '200 OK' : 'PENDING')),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: _isProbing
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.network_ping_rounded, size: 14),
                  label: Text(isKannada ? 'ಎಲ್ಲ ಎಂಡ್‌ಪಾಯಿಂಟ್‌ಗಳನ್ನು ಪರೀಕ್ಷಿಸಿ' : 'Probe All Endpoints'),
                  onPressed: _isProbing ? null : _probeAllEndpoints,
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 9)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _statusColor(String status) {
    if (status.contains('200') || status.contains('OK')) return AppTheme.statusAvailable;
    if (status.contains('OFFLINE') || status.contains('ERR')) return AppTheme.statusCrush;
    return AppTheme.textMuted;
  }

  Widget _buildDbRow(String table, String count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(table, style: GoogleFonts.spaceGrotesk(fontSize: 11, color: AppTheme.textSecondary))),
          Text(count, style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.brandCyan)),
        ],
      ),
    );
  }

  Widget _buildApiRouteRow(String route, String desc, String status, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(route, style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                Text(desc, style: GoogleFonts.dmSans(fontSize: 9.5, color: AppTheme.textMuted)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)),
            child: Text(status, style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: color)),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// ADMIN SETTINGS MODAL SHEET (GATEWAY, NETWORK & PREFERENCES)
// ============================================================================
class AdminSettingsSheet extends ConsumerStatefulWidget {
  const AdminSettingsSheet({super.key});

  @override
  ConsumerState<AdminSettingsSheet> createState() => _AdminSettingsSheetState();
}

class _AdminSettingsSheetState extends ConsumerState<AdminSettingsSheet> {
  late TextEditingController _urlController;
  bool _isTesting = false;
  bool? _testSuccess;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: ref.read(baseUrlConfigProvider));
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) {
      setState(() {
        _testSuccess = false;
        _testMessage = 'Please enter a valid URL';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testSuccess = null;
      _testMessage = null;
    });

    final sw = Stopwatch()..start();
    try {
      final cleanUrl = rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );
      final res = await dio.get('$cleanUrl/health');
      sw.stop();

      if (res.statusCode == 200) {
        final data = res.data;
        final dev = data is Map ? (data['services']?['model_device'] ?? 'API Ready') : 'API Ready';
        setState(() {
          _isTesting = false;
          _testSuccess = true;
          _testMessage = 'Connected (200 OK, ${sw.elapsedMilliseconds}ms) • Device: $dev';
        });
      } else {
        setState(() {
          _isTesting = false;
          _testSuccess = false;
          _testMessage = 'HTTP ${res.statusCode}: ${res.statusMessage}';
        });
      }
    } catch (e) {
      sw.stop();
      String errStr = e.toString();
      if (e is DioException) {
        if (e.type == DioExceptionType.connectionTimeout) {
          errStr = 'Connection timed out (3s). Verify Wi-Fi network and laptop IP.';
        } else if (e.type == DioExceptionType.connectionError) {
          errStr = 'Connection refused. Ensure backend daemon is running on port 8000.';
        } else {
          errStr = e.message ?? e.toString();
        }
      }
      setState(() {
        _isTesting = false;
        _testSuccess = false;
        _testMessage = errStr;
      });
    }
  }

  Future<void> _saveAndApply() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) return;

    final cleanUrl = rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
    await ref.read(serverConfigProvider.notifier).setBaseUrl(cleanUrl);
    await ref.read(baseUrlConfigProvider.notifier).setUrl(cleanUrl);

    // Refresh all transit providers immediately
    ref.invalidate(backendHealthProvider);
    ref.invalidate(fleetStatusProvider);
    ref.invalidate(routesProvider);
    ref.invalidate(fleetOperationsProvider);

    if (mounted) {
      Navigator.of(context).pop();
      final isKannada = ref.read(kannadaModeProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.surfaceCard,
          content: Text(
            isKannada
                ? 'ಗೇಟ್‌ವೇ ಬದಲಾಯಿಸಲಾಗಿದೆ: $cleanUrl. ಮರುಸಂಪರ್ಕಿಸಲಾಗುತ್ತಿದೆ...'
                : 'Gateway updated to $cleanUrl. Reconnecting live telemetry...',
            style: const TextStyle(color: AppTheme.textPrimary),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final isOnlineAsync = ref.watch(backendHealthProvider);

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.voidCanvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderContrast,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.settings_outlined, color: AppTheme.brandPrimary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      isKannada ? 'ನಿರ್ವಾಹಕ ಗೇಟ್‌ವೇ ಮತ್ತು ಸಂಯೋಜನೆಗಳು' : 'Admin Gateway & Settings',
                      style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Live status banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  isOnlineAsync.when(
                    data: (online) => Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: online ? AppTheme.statusAvailable : AppTheme.statusCrush,
                        shape: BoxShape.circle,
                      ),
                    ),
                    loading: () => const SizedBox(width: 8, height: 8, child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (_, __) => Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppTheme.statusCrush, shape: BoxShape.circle)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isOnlineAsync.maybeWhen(
                      data: (online) => online
                          ? (isKannada ? 'ಸರ್ವರ್ ಸಂಪರ್ಕಗೊಂಡಿದೆ (200 OK)' : 'Backend Connected (200 OK)')
                          : (isKannada ? 'ಸರ್ವರ್ ಆಫ್‌ಲೈನ್' : 'Backend Disconnected (Offline)'),
                      orElse: () => isKannada ? 'ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ...' : 'Checking...',
                    ),
                    style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Backend Gateway Configuration
            Text(
              isKannada ? 'ಬ್ಯಾಕೆಂಡ್ ಗೇಟ್‌ವೇ URL' : 'FastAPI Backend Gateway URL',
              style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              isKannada ? 'ಲ್ಯಾಪ್‌ಟಾಪ್‌ನ Wi-Fi IP ವಿಳಾಸವನ್ನು ನಮೂದಿಸಿ (ಉದಾ: http://10.99.158.191:8000)' : 'Enter laptop Wi-Fi IP address (e.g., http://10.99.158.191:8000).',
              style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _urlController,
              style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
              decoration: InputDecoration(
                hintText: 'http://10.99.158.191:8000',
                prefixIcon: const Icon(Icons.dns_rounded, size: 18, color: AppTheme.brandPrimary),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 16),
                  onPressed: () => _urlController.clear(),
                ),
                filled: true,
                fillColor: AppTheme.surfaceHigh,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderSubtle)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderSubtle)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.brandPrimary, width: 1.5)),
              ),
            ),
            const SizedBox(height: 8),

            // Quick presets
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    isKannada ? 'ಪೂರ್ವನಿಯೋಜನೆಗಳು:' : 'Presets:',
                    style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    label: Text('10.99.158.191 (Wi-Fi)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                    padding: EdgeInsets.zero,
                    backgroundColor: AppTheme.surfaceHigh,
                    onPressed: () {
                      _urlController.text = 'http://10.99.158.191:8000';
                      _testConnection();
                    },
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    label: Text('10.0.2.2 (Emulator)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                    padding: EdgeInsets.zero,
                    backgroundColor: AppTheme.surfaceHigh,
                    onPressed: () {
                      _urlController.text = 'http://10.0.2.2:8000';
                      _testConnection();
                    },
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    label: Text('127.0.0.1 (Localhost)', style: GoogleFonts.spaceGrotesk(fontSize: 10.5)),
                    padding: EdgeInsets.zero,
                    backgroundColor: AppTheme.surfaceHigh,
                    onPressed: () {
                      _urlController.text = 'http://127.0.0.1:8000';
                      _testConnection();
                    },
                  ),
                ],
              ),
            ),

            if (_testMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: (_testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: (_testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush).withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(
                      _testSuccess == true ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                      size: 16,
                      color: _testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _testMessage!,
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _testSuccess == true ? AppTheme.statusAvailable : AppTheme.statusCrush,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: _isTesting
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_check_rounded, size: 14),
                    label: Text(isKannada ? 'ಸಂಪರ್ಕ ಪರೀಕ್ಷಿಸಿ' : 'Test Connection'),
                    onPressed: _isTesting ? null : _testConnection,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: const BorderSide(color: AppTheme.brandPrimary),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.cloud_done_rounded, size: 14),
                    label: Text(isKannada ? 'ಉಳಿಸಿ & ಸಂಪರ್ಕಿಸಿ' : 'Save & Connect'),
                    onPressed: _saveAndApply,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandPrimary,
                      foregroundColor: AppTheme.textInverse,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Reset button
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.restore_rounded, size: 14),
                label: Text(isKannada ? 'ಡೀಫಾಲ್ಟ್‌ಗೆ ಮರುಹೊಂದಿಸಿ' : 'Reset to Default IP', style: GoogleFonts.dmSans(fontSize: 11)),
                onPressed: () {
                  _urlController.text = ApiConstants.defaultBaseUrl;
                  _testConnection();
                },
              ),
            ),
            const Divider(height: 20, color: AppTheme.borderSubtle),

            // Language Switcher Tile
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isKannada ? 'ಅಪ್ಲಿಕೇಶನ್ ಭಾಷೆ' : 'Application Language',
                      style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                    Text(
                      isKannada ? 'ಕನ್ನಡ ಸಕ್ರಿಯವಾಗಿದೆ' : 'English is active',
                      style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textMuted),
                    ),
                  ],
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('English')),
                    ButtonSegment(value: true, label: Text('ಕನ್ನಡ')),
                  ],
                  selected: {isKannada},
                  onSelectionChanged: (set) {
                    ref.read(kannadaModeProvider.notifier).state = set.first;
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Security badge
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_rounded, size: 16, color: AppTheme.brandCyan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'BMTC Admin • Package: com.bmtc.routeriot.admin • Security: JWT Session RBAC (require_admin) Active',
                      style: GoogleFonts.dmSans(fontSize: 10, color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 5: IOT & HARDWARE SENSOR FUSION DIAGNOSTICS
// ============================================================================
final hardwareSensorsStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  try {
    final api = ref.watch(apiClientProvider);
    final res = await api.getSensorStatus();
    if (res.statusCode == 200 && res.data is Map) {
      return (res.data as Map).cast<String, dynamic>();
    }
  } catch (_) {}
  return {
    'total_sensors': 0,
    'online_count': 0,
    'physical_sensors_online': 0,
    'simulated_sensors_online': 0,
    'sensors': <Map<String, dynamic>>[],
  };
});

class AdminHardwareDiagnosticsTab extends ConsumerWidget {
  const AdminHardwareDiagnosticsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fleetOps = ref.watch(fleetOperationsProvider);
    final sensorsAsync = ref.watch(hardwareSensorsStatusProvider);
    final isKn = ref.watch(kannadaModeProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandPrimary, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.sensors_rounded, color: AppTheme.brandPrimary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isKn ? 'ESP32 ಮತ್ತು ಡ್ಯುಯಲ್ VL53L0X ಹಾರ್ಡ್‌ವೇರ್ ಗೇಟ್‌ವೇ' : 'ESP32 & DUAL VL53L0X HARDWARE GATEWAY',
                      style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 20, color: AppTheme.brandPrimary),
                    tooltip: isKn ? 'ಮರುಪರಿಶೀಲಿಸಿ' : 'Probe Status',
                    onPressed: () => ref.refresh(hardwareSensorsStatusProvider),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isKn
                    ? 'ಭೌತಿಕ ಪ್ರಯಾಣಿಕ ಎಣಿಕೆ ಇಂಟರ್ಫೇಸ್: GPIO 18/19 XSHUT ಮತ್ತು I2C 0x30/0x31 ವಿಳಾಸಗಳೊಂದಿಗೆ ಡ್ಯುಯಲ್ VL53L0X ಸೆನ್ಸರ್‌ಗಳನ್ನು ಸಂಪರ್ಕಿಸುತ್ತದೆ.'
                    : 'Physical passenger counting interface: Dual STMicroelectronics VL53L0X Time-of-Flight sensors on shared I2C (SDA=21, SCL=22) with independent XSHUT pins (GPIO 18=0x30, GPIO 19=0x31).',
                style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Live Sensors Status Section
        sensorsAsync.when(
          data: (data) {
            final total = data['total_sensors'] as int? ?? 0;
            final online = data['online_count'] as int? ?? 0;
            final physical = data['physical_sensors_online'] as int? ?? 0;
            final sensorsList = (data['sensors'] as List?)?.cast<Map<dynamic, dynamic>>() ?? [];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // KPI Summary Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isKn ? 'ಒಟ್ಟು ಸೆನ್ಸರ್‌ಗಳು' : 'Total Sensors', style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                            const SizedBox(height: 4),
                            Text('$total', style: GoogleFonts.spaceGrotesk(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isKn ? 'ಭೌತಿಕ ಹಾರ್ಡ್‌ವೇರ್' : 'Physical Online', style: const TextStyle(fontSize: 11, color: AppTheme.statusAvailable)),
                            const SizedBox(height: 4),
                            Text('$physical', style: GoogleFonts.spaceGrotesk(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.statusAvailable)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isKn ? 'ಆನ್‌ಲೈನ್ ಸ್ಥಿತಿ' : 'Gateway Status', style: const TextStyle(fontSize: 11, color: AppTheme.brandPrimary)),
                            const SizedBox(height: 4),
                            Text(online > 0 ? 'ACTIVE' : 'STANDBY', style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700, color: online > 0 ? AppTheme.statusAvailable : AppTheme.statusModerate)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Registered Sensors List
                if (sensorsList.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.voidCanvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Center(
                      child: Text(
                        isKn ? 'ಯಾವುದೇ ಭೌತಿಕ ESP32 ಸೆನ್ಸರ್‌ಗಳು ಸಂಪರ್ಕಗೊಂಡಿಲ್ಲ. ಹಾರ್ಡ್‌ವೇರ್ ಬೂಟ್ ಆದಾಗ ಸ್ವಯಂಚಾಲಿತವಾಗಿ ನೋಂದಾಯಿಸುತ್ತದೆ.' : 'No active ESP32 edge gateways registered. Physical hardware will register on boot via POST /sensors/ingest.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ),
                  )
                else
                  ...sensorsList.map((s) {
                    final sid = s['sensor_id']?.toString() ?? 'ESP32_UNKNOWN';
                    final bid = s['bus_id']?.toString() ?? 'BMTC_BUS';
                    final stype = s['sensor_type']?.toString() ?? 'DUAL_VL53L0X';
                    final status = s['status']?.toString() ?? 'OFFLINE';
                    final isSim = s['is_simulated'] == true;
                    final boardings = s['total_boardings'] ?? 0;
                    final alightings = s['total_alightings'] ?? 0;
                    final headcount = s['current_headcount'] ?? 0;
                    final lastSec = s['seconds_since_last_seen'] ?? 0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: status == 'ONLINE' ? AppTheme.statusAvailable : AppTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: status == 'ONLINE' ? AppTheme.statusAvailable : AppTheme.statusCrush,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(sid, style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isSim ? Colors.amber.withValues(alpha: 0.15) : const Color(0xff0F766E).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isSim ? 'SIMULATED' : 'PHYSICAL HARDWARE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isSim ? Colors.amber[800] : const Color(0xff0F766E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Bus: $bid  |  Sensor Model: $stype  |  Last Seen: ${lastSec}s ago', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text('Boarding (+): $boardings', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.statusAvailable)),
                              const SizedBox(width: 14),
                              Text('Alighting (-): $alightings', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.statusCrush)),
                              const Spacer(),
                              Text('Reconciled Pax: $headcount', style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.brandPrimary)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (err, _) => Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('Sensor probe error: $err', style: const TextStyle(fontSize: 11, color: Colors.red)),
          ),
        ),
        const SizedBox(height: 16),

        // Live CAN-Bus Serial Stream
        Text(isKn ? 'ಕ್ಯಾನ್-ಬಸ್ ಮತ್ತು ಸೀರಿಯಲ್ ಟೆಲಿಮೆಟ್ರಿ ಲಾಗ್‌ಗಳು' : 'CAN-BUS & SERIAL TELEMETRY LOGS (115200 BAUD)', style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        Container(
          height: 220,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.voidCanvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.borderContrast),
          ),
          child: ListView.builder(
            itemCount: fleetOps.serialCanBusStream.length,
            itemBuilder: (ctx, i) {
              final line = fleetOps.serialCanBusStream[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  line,
                  style: GoogleFonts.firaCode(fontSize: 10, color: line.contains('YOLO') ? AppTheme.brandCyan : AppTheme.textSecondary),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
