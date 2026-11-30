import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/constants/api_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';
import '../services/location_service.dart';

/// Screen 8: Commuter Profile & Telemetry Preferences (/settings)
/// Manages commute impact statistics, Google Maps platform configuration,
/// smart redirection sensitivity thresholds, bilingual language toggles,
/// backend gateway connection testing, and hardware audit specs.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _urlController;
  bool _isTestingGateway = false;
  String? _gatewayResult;
  bool _isRefreshingGps = false;

  @override
  void initState() {
    super.initState();
    final currentUrl = ref.read(baseUrlConfigProvider);
    _urlController = TextEditingController(text: currentUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTestingGateway = true;
      _gatewayResult = null;
    });

    final newUrl = _urlController.text.trim();
    ref.read(baseUrlConfigProvider.notifier).setUrl(newUrl);

    final isOk = await ref.read(transitRepositoryProvider).pingBackend();

    setState(() {
      _isTestingGateway = false;
      _gatewayResult = isOk
          ? 'Connected successfully (HTTP 200 OK • Gateway Ready)'
          : 'Could not connect to backend gateway. Verify IP & port 8000.';
    });

    ref.invalidate(backendHealthProvider);
  }

  Future<void> _refreshGpsLocation() async {
    setState(() {
      _isRefreshingGps = true;
    });

    await ref.read(userLocationProvider.notifier).refreshGpsLocation();

    setState(() {
      _isRefreshingGps = false;
    });

    if (mounted) {
      final loc = ref.read(userLocationProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.surfaceCard,
          content: Text(
            'GPS Location updated: ${loc.nearestLandmark} (±${loc.accuracyMeters.toStringAsFixed(0)}m)',
            style: GoogleFonts.spaceGrotesk(color: AppTheme.brandPrimary),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final threshold = ref.watch(redirectionThresholdProvider);
    final healthAsync = ref.watch(backendHealthProvider);
    final mapMode = ref.watch(mapDisplayModeProvider);
    final userLoc = ref.watch(userLocationProvider);

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada
              ? 'ಸೆಟ್ಟಿಂಗ್ಸ್ & ಟೆಲಿಮೆಟ್ರಿ ಪ್ರಾಶಸ್ತ್ಯಗಳು'
              : 'Settings & Telemetry Preferences',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ==========================================
            // 1. GOOGLE MAPS TRANSIT & DISPLAY PREFERENCES
            // ==========================================
            _buildSectionHeader(isKannada
                ? 'ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್ ಮತ್ತು ನಕ್ಷೆ ಪ್ರದರ್ಶನ'
                : 'GOOGLE MAPS TRANSIT & DISPLAY PREFERENCES'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.map_rounded,
                              size: 18, color: AppTheme.brandCyan),
                          const SizedBox(width: 8),
                          Text(
                            isKannada ? 'ನಕ್ಷೆ ಪ್ರದರ್ಶನ ಮೋಡ್' : 'Google Maps Transit Overlay',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.brandCyan.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: AppTheme.brandCyan.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'MAPS SDK ACTIVE',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandCyan,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isKannada
                        ? 'ಬೆಂಗಳೂರು ಬಿಎಂಟಿಸಿ ಮಾರ್ಗಗಳು ಮತ್ತು ಲೈವ್ ಜಿಪಿಎಸ್ ಬಸ್‌ಗಳನ್ನು ನಕ್ಷೆಯಲ್ಲಿ ವೀಕ್ಷಿಸಿ.'
                        : 'Interactive live road tiles, polyline routing, and commuter positioning across Bengaluru BMTC corridors.',
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _buildMapModeOption(
                        'GOOGLE_MAPS',
                        isKannada ? 'ಬಹು-ಮಾದರಿ (ಎಲ್ಲ)' : 'Multi-Modal (All)',
                        Icons.hub_rounded,
                        mapMode,
                      ),
                      const SizedBox(width: 8),
                      _buildMapModeOption(
                        'BUS_ONLY',
                        isKannada ? 'ಬಿಎಂಟಿಸಿ ಮಾತ್ರ' : 'BMTC & KSRTC',
                        Icons.directions_bus_rounded,
                        mapMode,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // 3. COMMUTER HARDWARE GEOLOCATION (GPS)
            // ==========================================
            _buildSectionHeader(isKannada
                ? 'ಪ್ರಯಾಣಿಕರ ಜಿಯೋಲೊಕೇಶನ್ ಮತ್ತು ಜಿಪಿಎಸ್'
                : 'COMMUTER GEOLOCATION & GPS ENGINE'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            userLoc.isGpsActive
                                ? Icons.gps_fixed_rounded
                                : Icons.location_on_rounded,
                            size: 18,
                            color: userLoc.isGpsActive
                                ? AppTheme.statusAvailable
                                : AppTheme.brandPrimary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            userLoc.isGpsActive
                                ? 'Hardware GPS Active'
                                : 'BMTC Preset Location',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: (userLoc.isGpsActive
                                  ? AppTheme.statusAvailable
                                  : AppTheme.brandPrimary)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: (userLoc.isGpsActive
                                    ? AppTheme.statusAvailable
                                    : AppTheme.brandPrimary)
                                .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          '±${userLoc.accuracyMeters.toStringAsFixed(0)}M ACCURACY',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: userLoc.isGpsActive
                                ? AppTheme.statusAvailable
                                : AppTheme.brandPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Landmark & Coordinates Details
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDim,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userLoc.nearestLandmark,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Coordinates: ${userLoc.latitude.toStringAsFixed(5)}, ${userLoc.longitude.toStringAsFixed(5)}',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Nearest Stop: ${userLoc.nearestStopName} (${userLoc.distanceToNearestStopMeters.round()}m away • ${userLoc.walkingMinutesToNearestStop} min walk)',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.brandCyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Station Presets Quick Switcher
                  Text(
                    'Quick Station Presets:',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: LocationService.presetStops.map((preset) {
                        final isCurrent =
                            (userLoc.latitude - preset.latitude).abs() <
                                    0.001 &&
                                (userLoc.longitude - preset.longitude).abs() <
                                    0.001;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: () {
                              ref
                                  .read(userLocationProvider.notifier)
                                  .setPresetLocation(preset);
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? AppTheme.brandPrimary
                                        .withValues(alpha: 0.18)
                                    : AppTheme.surfaceDim,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isCurrent
                                      ? AppTheme.brandPrimary
                                      : AppTheme.borderContrast,
                                ),
                              ),
                              child: Text(
                                preset.name,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: isCurrent
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isCurrent
                                      ? AppTheme.brandPrimary
                                      : AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Re-acquire GPS button
                  ElevatedButton.icon(
                    icon: _isRefreshingGps
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppTheme.textInverse),
                          )
                        : const Icon(Icons.my_location_rounded, size: 16),
                    label: Text(_isRefreshingGps
                        ? 'Acquiring Device GPS...'
                        : 'Acquire Current Device Location'),
                    onPressed: _isRefreshingGps ? null : _refreshGpsLocation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandPrimary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // 4. BILINGUAL LANGUAGE PREFERENCE
            // ==========================================
            _buildSectionHeader(
                isKannada ? 'ಪ್ರಾದೇಶಿಕ ಭಾಷಾ ಆಯ್ಕೆ' : 'REGIONAL WAYFINDING'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ಕನ್ನಡ ಇಂಟರ್‌ಫೇಸ್ (Kannada UI)',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Adhere to KSRTC/BMTC bilingual signage standards',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: isKannada,
                    activeColor: AppTheme.brandPrimary,
                    onChanged: (val) {
                      ref.read(kannadaModeProvider.notifier).state = val;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // 5. SMART REDIRECTION SENSITIVITY THRESHOLD
            // ==========================================
            _buildSectionHeader(isKannada
                ? 'ಸ್ಮಾರ್ಟ್ ರೀಡೈರೆಕ್ಷನ್ ಸೂಕ್ಷ್ಮತೆ'
                : 'SMART REDIRECTION TRIGGER SENSITIVITY'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Automatically recommend express flyover detours when surface bus occupancy reaches:',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildThresholdOption(70, '70% Load', threshold),
                      const SizedBox(width: 8),
                      _buildThresholdOption(75, '75% (Default)', threshold),
                      const SizedBox(width: 8),
                      _buildThresholdOption(85, '85% Crush', threshold),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // 6. BACKEND GATEWAY CONFIGURATION & PING
            // ==========================================
            _buildSectionHeader(isKannada
                ? 'ಬ್ಯಾಕೆಂಡ್ ಟೆಲಿಮೆಟ್ರಿ ಗೇಟ್‌ವೇ'
                : 'BACKEND TELEMETRY GATEWAY'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Gateway URL Endpoint',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      healthAsync.when(
                        data: (ok) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: ok
                                ? AppTheme.statusAvailable
                                    .withValues(alpha: 0.15)
                                : AppTheme.statusModerate
                                    .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            ok ? 'ONLINE (200 OK)' : 'OFFLINE',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: ok
                                  ? AppTheme.statusAvailable
                                  : AppTheme.statusModerate,
                            ),
                          ),
                        ),
                        loading: () => const Text('Checking...'),
                        error: (_, __) => const Text('Error'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _urlController,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppTheme.surfaceDim,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppTheme.borderContrast),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        icon: _isTestingGateway
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.textInverse),
                              )
                            : const Icon(Icons.network_check_rounded, size: 16),
                        label: Text(_isTestingGateway
                            ? 'Testing...'
                            : 'Test Gateway Ping'),
                        onPressed: _isTestingGateway ? null : _testConnection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandPrimary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          _urlController.text = ApiConstants.defaultBaseUrl;
                          ref.read(baseUrlConfigProvider.notifier).setUrl(
                                ApiConstants.defaultBaseUrl,
                              );
                          _testConnection();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                        child: const Text('Reset Wi-Fi IP'),
                      ),
                    ],
                  ),
                  if (_gatewayResult != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _gatewayResult!,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _gatewayResult!.contains('success')
                            ? AppTheme.statusAvailable
                            : AppTheme.statusCrush,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ==========================================
            // 7. HARDWARE & SENSOR CONTRACT SUMMARY
            // ==========================================
            _buildSectionHeader(isKannada
                ? 'ಹಾರ್ಡ್‌ವೇರ್ ಮತ್ತು ಎಡ್ಜ್ ಟೆಲಿಮೆಟ್ರಿ'
                : 'HARDWARE & EDGE TELEMETRY CONTRACT'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHardwareSpec('Overhead Passenger Counter',
                      'Dual-beam 940nm VCSEL Time-of-Flight (ToF)'),
                  const SizedBox(height: 8),
                  _buildHardwareSpec('Ticketing Corroboration',
                      'Electronic Ticketing Machine (ETM) Sync <0.8% error'),
                  const SizedBox(height: 8),
                  _buildHardwareSpec('Vehicle Location & Speed',
                      'AVL GPS streaming 2.5s headway velocity & segment'),
                  const SizedBox(height: 8),
                  _buildHardwareSpec('Computer Vision Engine',
                      'YOLO26n + ByteTrack 640px 10-frame debounce gate'),
                  const SizedBox(height: 8),
                  _buildHardwareSpec('Crowd Inference Core',
                      'XGBoost multi-sensor model on Raspberry Pi 5 CM4'),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.spaceGrotesk(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        color: AppTheme.textMuted,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _buildMapModeOption(
      String key, String label, IconData icon, String current) {
    final isSelected = key == current;
    return Expanded(
      child: InkWell(
        onTap: () {
          ref.read(mapDisplayModeProvider.notifier).state = key;
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.brandCyan.withValues(alpha: 0.15)
                : AppTheme.surfaceDim,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppTheme.brandCyan : AppTheme.borderContrast,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? AppTheme.brandCyan : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                  color:
                      isSelected ? AppTheme.brandCyan : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThresholdOption(int value, String label, int current) {
    final isSelected = value == current;
    return Expanded(
      child: InkWell(
        onTap: () {
          ref.read(redirectionThresholdProvider.notifier).state = value;
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.brandPrimary.withValues(alpha: 0.15)
                : AppTheme.surfaceDim,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color:
                  isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
              width: 1.2,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color:
                    isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHardwareSpec(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.dmSans(
            fontSize: 11.5,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
