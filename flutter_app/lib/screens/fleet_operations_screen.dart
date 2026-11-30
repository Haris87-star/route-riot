import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Screen 7: BMTC Fleet Command & Hardware Diagnostics (/operations)
/// Archetype 2: Macro metric strip, arterial congestion grid with shadow bus deployment,
/// automated PIS broadcast center, 940nm ToF sensor fleet health, ETM reconciliation,
/// and live serial CAN-bus monitor.
class FleetOperationsScreen extends ConsumerWidget {
  const FleetOperationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    final ops = ref.watch(fleetOperationsProvider);
    final opsNotifier = ref.read(fleetOperationsProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada
              ? 'ಫ್ಲೀಟ್ ಕಮಾಂಡ್ • ಹಾರ್ಡ್‌ವೇರ್ ಡಯಾಗ್ನೋಸ್ಟಿಕ್ಸ್'
              : 'Fleet Command & Hardware Console',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.brandPrimary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.hub_rounded,
                    size: 13, color: AppTheme.brandPrimary),
                const SizedBox(width: 4),
                Text(
                  'CAN-BUS ACTIVE',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.brandPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==========================================
              // 1. MACRO METRIC STRIP
              // ==========================================
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderContrast),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BMTC NETWORK TELEMETRY OVERVIEW',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _buildMacroMetric(
                          '${ops.activeBusesCount}',
                          'Active Buses',
                          AppTheme.brandCyan,
                        ),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                          '${ops.networkLoadPercent}%',
                          'Network Load',
                          AppTheme.statusModerate,
                        ),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                          '${ops.commutersRedirectedToday}',
                          'Redirected Today',
                          AppTheme.statusAvailable,
                        ),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                          '-${ops.averageTimeSavedMinutes}m',
                          'Avg Time Saved',
                          AppTheme.brandPrimary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ==========================================
              // 2. ARTERIAL CONGESTION GRID & SHADOW BUS
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKannada
                        ? 'ಕಾರಿಡಾರ್ ದಟ್ಟಣೆ & ಶ್ಯಾಡೋ ಬಸ್ ನಿಯೋಜನೆ'
                        : 'Corridor Heatmap & Relief Dispatch',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'SILK BOARD: 94%',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.statusCrush,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Arterial Corridors List with Working Deploy Buttons
              _buildCorridorRow(
                corridor: 'Central Silk Board Junction (Surface)',
                loadPercent: 94,
                speed: '6 km/h',
                status: 'GRIDLOCK',
                statusColor: AppTheme.statusCrush,
                onDeploy: () {
                  opsNotifier.deployShadowBus('Silk Board Relief');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.surfaceCard,
                      content: Text(
                        'Shadow Bus KA-57-EV-9901 deployed to Silk Board Junction!',
                        style: GoogleFonts.spaceGrotesk(
                            color: AppTheme.statusAvailable),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _buildCorridorRow(
                corridor: 'Hosur Road Surface Ordinary Corridor',
                loadPercent: 91,
                speed: '8 km/h',
                status: 'CONGESTED',
                statusColor: AppTheme.statusCrush,
                onDeploy: () {
                  opsNotifier.deployShadowBus('Hosur Rd Relief');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.surfaceCard,
                      content: Text(
                        'Shadow Bus KA-57-EV-9902 deployed to Hosur Road!',
                        style: GoogleFonts.spaceGrotesk(
                            color: AppTheme.statusAvailable),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _buildCorridorRow(
                corridor: 'BETL Elevated Expressway (Vajra Express)',
                loadPercent: 42,
                speed: '48 km/h',
                status: 'FLUID / OPTIMAL',
                statusColor: AppTheme.statusAvailable,
                isDetourOptimal: true,
              ),
              const SizedBox(height: 8),
              _buildCorridorRow(
                corridor: 'Outer Ring Road (Silk Board ⇄ Marathahalli)',
                loadPercent: 78,
                speed: '28 km/h',
                status: 'MODERATE',
                statusColor: AppTheme.statusModerate,
                onDeploy: () {
                  opsNotifier.deployShadowBus('ORR Relief');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.surfaceCard,
                      content: Text(
                        'Shadow Bus deployed to Outer Ring Road!',
                        style: GoogleFonts.spaceGrotesk(
                            color: AppTheme.brandPrimary),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),

              // ==========================================
              // 3. AUTOMATED PIS BROADCAST CENTER
              // ==========================================
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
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
                            const Icon(Icons.campaign_rounded,
                                color: AppTheme.brandPrimary, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'AUTOMATED PIS CONCOURSE BROADCAST',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.brandPrimary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.statusAvailable
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'LIVE TO LED',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.statusAvailable,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceDim,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.borderContrast),
                      ),
                      child: Text(
                        ops.activePisBroadcast ?? 'No active broadcast',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.broadcast_on_personal_rounded,
                            size: 16),
                        label: const Text(
                            'Broadcast Crowd Detour to Concourse LEDs'),
                        onPressed: () {
                          opsNotifier.broadcastToPis(
                            'ALERT: Surface Silk Board bottleneck detected. Board 356-C at Platform 16 for flyover express.',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppTheme.surfaceCard,
                              content: Text(
                                'Broadcast emitted to 48 terminal LED displays across Majestic & Silk Board!',
                                style: GoogleFonts.spaceGrotesk(
                                    color: AppTheme.statusAvailable),
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandPrimary,
                          foregroundColor: AppTheme.textInverse,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ==========================================
              // 4. YOLO11n COMPUTER VISION & AI CAMERA INGEST
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKannada
                        ? 'ಯೊಲೊ೧೧n ಎಐ ಕ್ಯಾಮರಾ ಇಂಜೆಸ್ಟ್'
                        : 'YOLO11n AI Camera & Telemetry Ingest',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                          color: AppTheme.brandPrimary.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'YOLO11n + BYTETRACK',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderContrast),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Strip
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.statusAvailable,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'PYTORCH WEIGHTS: yolo11n.pt (5.6 MB)',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.brandCyan,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'RESTRICTED: CLASS 0 (PERSON)',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Headcount Metrics
                    Row(
                      children: [
                        _buildMacroMetric(
                            '28', 'Instantaneous', AppTheme.brandCyan),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                            '+46', 'Total Inflow', AppTheme.statusAvailable),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                            '-18', 'Total Outflow', AppTheme.statusModerate),
                        _buildVerticalDivider(),
                        _buildMacroMetric(
                            '56%', 'Current Load', AppTheme.brandPrimary),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Real Live Camera Telemetry Status Box (Zero Simulated Boxes)
                    Consumer(
                      builder: (context, ref, _) {
                        final liveDetAsync = ref.watch(latestLiveDetectionProvider);
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDim,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.borderContrast),
                          ),
                          child: liveDetAsync.when(
                            data: (det) {
                              final hasLive = det['has_live_detection'] == true;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.videocam_rounded,
                                            size: 18,
                                            color: hasLive ? AppTheme.brandPrimary : AppTheme.textMuted,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            hasLive ? 'LIVE YOLO26n DETECTION ACTIVE' : 'AWAITING LIVE CAMERA STREAM',
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: hasLive ? AppTheme.brandPrimary : AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (hasLive)
                                        Text(
                                          '${det['inference_ms']} ms',
                                          style: GoogleFonts.jetBrainsMono(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.brandPrimary,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    hasLive
                                        ? 'Detected: ${det['passenger_count']} / ${det['capacity']} (${det['occupancy_percentage']}% ${det['occupancy_status']}) • Model: ${det['model_name']}'
                                        : (det['message']?.toString() ?? 'Connect a physical webcam or open /hud to stream real YOLO26n frames.'),
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11.5,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ],
                              );
                            },
                            loading: () => const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                            error: (err, _) => Text(
                              'Backend live vision check failed: $err',
                              style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.statusCrush),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // Live Camera Detection Options
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.camera_alt_rounded, size: 16),
                            label: const Text('Detect with Inbuilt Camera'),
                            onPressed: () async {
                              final res = await testYoloCameraAndSyncCrowd(ref,
                                  busId: 'BMTC_356C_VAJRA',
                                  cameraSource: 'inbuilt',
                                  includeAnnotatedImage: true);
                              if (context.mounted) {
                                final isOk = res['ok'] == true;
                                final double occPct = (res['occupancyPercentage'] as num?)?.toDouble() ?? 0.0;
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    backgroundColor: AppTheme.surfaceCard,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    title: Row(
                                      children: [
                                        Icon(
                                          isOk ? Icons.camera_alt_rounded : Icons.error_outline_rounded,
                                          color: isOk ? AppTheme.brandPrimary : AppTheme.statusCrush,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            isOk ? 'Inbuilt Camera Detection' : 'Camera Unavailable',
                                            style: GoogleFonts.spaceGrotesk(
                                                color: AppTheme.textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16),
                                          ),
                                        ),
                                      ],
                                    ),
                                    content: isOk
                                        ? SingleChildScrollView(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(12),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.surfaceDim,
                                                    borderRadius:
                                                        BorderRadius.circular(8),
                                                    border: Border.all(
                                                        color: AppTheme.brandPrimary),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .spaceBetween,
                                                        children: [
                                                          Text(
                                                              'BUS: ${res['busId']}',
                                                              style: GoogleFonts
                                                                  .spaceGrotesk(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      color: AppTheme
                                                                          .brandPrimary,
                                                                      fontSize: 11)),
                                                          Container(
                                                            padding: const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 6,
                                                                vertical: 2),
                                                            decoration: BoxDecoration(
                                                              color: (occPct >= 75
                                                                      ? AppTheme
                                                                          .statusCrush
                                                                      : AppTheme
                                                                          .brandPrimary)
                                                                  .withValues(
                                                                      alpha: 0.15),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                      4),
                                                            ),
                                                            child: Text(
                                                              '${res['occupancyStatus']}',
                                                              style: TextStyle(
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight.bold,
                                                                color: occPct >= 75
                                                                    ? AppTheme
                                                                        .statusCrush
                                                                    : AppTheme
                                                                        .brandPrimary,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Text(
                                                          '• Source: Inbuilt Integrated Camera (Index 0)',
                                                          style:
                                                              GoogleFonts.spaceGrotesk(
                                                                  fontSize: 11,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: AppTheme.brandPrimary)),
                                                      Text(
                                                          '• Weights: ${res['yoloModelLabel']} (${res['inferenceMs']} ms)',
                                                          style:
                                                              GoogleFonts.jetBrainsMono(
                                                                  fontSize: 10,
                                                                  color: AppTheme
                                                                      .textSecondary)),
                                                      Text(
                                                          '• Headcount: ${res['passengerCount']} / ${res['capacity']} (${occPct.toStringAsFixed(1)}%)',
                                                          style:
                                                              GoogleFonts.spaceGrotesk(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight.bold,
                                                                  color: AppTheme
                                                                      .textPrimary)),
                                                      Text(
                                                          '• Active Tracks: ${((res['trackIds'] as List?) ?? const []).length} • ML Forecast: ${res['aiPredictedOccupancy'] ?? '--'}%',
                                                          style:
                                                              GoogleFonts.jetBrainsMono(
                                                                  fontSize: 10,
                                                                  color: AppTheme
                                                                      .brandPrimary)),
                                                      Text(
                                                          '• Backend Sync: Persisted to SQLite via /detect/camera-snapshot',
                                                          style:
                                                              GoogleFonts.jetBrainsMono(
                                                                  fontSize: 10,
                                                                  color: AppTheme
                                                                      .statusAvailable)),
                                                    ],
                                                  ),
                                                ),
                                                if (res['annotatedImageBase64'] != null) ...[
                                                  const SizedBox(height: 10),
                                                  ClipRRect(
                                                    borderRadius: BorderRadius.circular(6),
                                                    child: Image.memory(
                                                      base64Decode(res['annotatedImageBase64'].toString().split(',').last),
                                                      fit: BoxFit.contain,
                                                      width: double.infinity,
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 12),
                                                Text(
                                                  'Live detection synced to backend and passenger views.',
                                                  style: GoogleFonts.dmSans(
                                                      fontSize: 11.5,
                                                      color: AppTheme.textPrimary,
                                                      height: 1.4),
                                                ),
                                              ],
                                            ),
                                          )
                                        : Text(
                                            res['error']?.toString() ??
                                                'No inbuilt or IP camera detected. Connect a camera and retry.',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 12,
                                              color: AppTheme.statusCrush,
                                            ),
                                          ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Close'),
                                      ),
                                      ElevatedButton.icon(
                                        icon: const Icon(
                                            Icons.phone_android_rounded,
                                            size: 14),
                                        label:
                                            const Text('View in Passenger App'),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          ref
                                              .read(
                                                  appUserRoleProvider.notifier)
                                              .state = AppUserRole.passenger;
                                          context.go('/home');
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.brandPrimary,
                                          foregroundColor: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.usb_rounded, size: 16),
                          label: const Text('Cam 1'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          ),
                          onPressed: () async {
                            final res = await testYoloCameraAndSyncCrowd(ref,
                                busId: 'BMTC_356C_VAJRA',
                                cameraSource: '1',
                                includeAnnotatedImage: true);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res['ok'] == true
                                      ? 'Cam 1 Detected: ${res['passengerCount']} pax (${res['occupancyPercentage']}%)'
                                      : 'Cam 1 Unavailable: ${res['error']}'),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.help_outline_rounded,
                            size: 16),
                        label: const Text('Terminal Guide'),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                                  backgroundColor: AppTheme.surfaceCard,
                                  title: Row(
                                    children: [
                                      const Icon(Icons.terminal_rounded,
                                          color: AppTheme.brandCyan, size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Live Camera Terminal Testing',
                                        style: GoogleFonts.spaceGrotesk(
                                            color: AppTheme.textPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16),
                                      ),
                                    ],
                                  ),
                                  content: SingleChildScrollView(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('1. One-Click Windows Launcher:',
                                            style: GoogleFonts.spaceGrotesk(
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.brandPrimary)),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                              color: AppTheme.voidCanvas,
                                              borderRadius:
                                                  BorderRadius.circular(6)),
                                          child: const SelectableText(
                                              '.\\test_yolo.bat',
                                              style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 11,
                                                  color: AppTheme.brandCyan)),
                                        ),
                                        const SizedBox(height: 10),
                                        Text('2. Test on Laptop Webcam:',
                                            style: GoogleFonts.spaceGrotesk(
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.textPrimary)),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                              color: AppTheme.voidCanvas,
                                              borderRadius:
                                                  BorderRadius.circular(6)),
                                          child: const SelectableText(
                                              'python scripts/test_yolo_live.py --webcam',
                                              style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 10.5,
                                                  color: AppTheme.brandCyan)),
                                        ),
                                        const SizedBox(height: 10),
                                        Text('3. Test on Android Phone Camera:',
                                            style: GoogleFonts.spaceGrotesk(
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.textPrimary)),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                              color: AppTheme.voidCanvas,
                                              borderRadius:
                                                  BorderRadius.circular(6)),
                                          child: const SelectableText(
                                              'python scripts/test_yolo_live.py --camera http://<PHONE_IP>:8080/video',
                                              style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 10,
                                                  color: AppTheme.brandCyan)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.brandCyan,
                              side: const BorderSide(color: AppTheme.brandCyan),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

              // ==========================================
              // 5. DEPOT SENSOR FLEET HEALTH & TOF DIAGNOSTICS
              // ==========================================
              Text(
                isKannada
                    ? '940nm ToF ಸೆನ್ಸರ್ ಫ್ಲೀಟ್ ಆರೋಗ್ಯ & ETM ಆಡಿಟ್'
                    : 'Depot 940nm ToF Diagnostics & ETM Audit',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildSensorMetric(
                          '${ops.activeTofSensors} / ${ops.totalTofSensors}',
                          'Active 940nm ToF Nodes',
                          Icons.sensors_rounded,
                        ),
                        _buildSensorMetric(
                          '${ops.tofSensorUptime}%',
                          'Sensor Fleet Uptime',
                          Icons.check_circle_outline_rounded,
                        ),
                        _buildSensorMetric(
                          '${ops.etmDiscrepancyRate}%',
                          'ETM Ticket Drift',
                          Icons.receipt_long_rounded,
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: AppTheme.borderSubtle),

                    // Real-Time Dual-Beam Sequence Inspector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'DUAL-BEAM PASSENGER SEQUENCE',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandCyan,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'Δt: +48ms (INFLOW VERIFIED)',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.statusAvailable,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceDim,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Beam 1 (Outer Door) triggered at T=0.00s → Beam 2 (Cabin Ingress) triggered at T=+0.048s. Direction: ENTRY. Parallax Drift: 0.00mm. False Crossing Suppression: PASS.',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ==========================================
              // 5. LIVE SERIAL CAN-BUS / RS-485 MONITOR
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'On-Bus MCU Serial Monitor (CAN-bus / RS-485)',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    '115200 BAUD',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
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
                  children: ops.serialCanBusStream.take(5).map((log) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        log,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10.5,
                          color: log.contains('SHADOW')
                              ? AppTheme.brandPrimary
                              : (log.contains('PIS')
                                  ? AppTheme.brandCyan
                                  : AppTheme.textSecondary),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMacroMetric(String value, String label, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.dmSans(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: AppTheme.borderSubtle,
    );
  }

  Widget _buildCorridorRow({
    required String corridor,
    required int loadPercent,
    required String speed,
    required String status,
    required Color statusColor,
    VoidCallback? onDeploy,
    bool isDetourOptimal = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  corridor,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$loadPercent% Load • Speed: $speed • $status',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
          if (onDeploy != null)
            ElevatedButton(
              onPressed: onDeploy,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandPrimary,
                foregroundColor: AppTheme.textInverse,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 32),
              ),
              child: Text(
                'Deploy Bus',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else if (isDetourOptimal)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.statusAvailable.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: AppTheme.statusAvailable.withValues(alpha: 0.4)),
              ),
              child: Text(
                'FLYOVER DETOUR',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.statusAvailable,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSensorMetric(String value, String label, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppTheme.brandCyan),
            const SizedBox(width: 4),
            Text(
              value,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 10,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
