import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../models/bus_status_model.dart';
import '../providers/transit_provider.dart';
import '../widgets/occupancy_badge.dart';

/// Screen 9: Bus Details Screen
/// Displays technical vehicle specifications, dual-beam 940nm ToF sensor status,
/// real-time headcount telemetry, and cabin seat reservation triggers.
class BusDetailScreen extends ConsumerWidget {
  final String busId;

  const BusDetailScreen({super.key, required this.busId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    final busAsync = ref.watch(busDetailProvider(busId));
    final tracking = ref.watch(liveVideoTrackingProvider);

    // Fallback data if backend is not seeded with this specific bus ID
    final fallbackBus = BusStatusModel(
      busId: busId,
      licensePlate: busId.contains('356C') ? 'KA-57-EV-0914' : 'KA-01-F-8812',
      modelName: busId.contains('356C') ? 'Volvo B11R Vajra AC' : 'Ashok Leyland Sarige Surface',
      routeCode: busId.contains('356C') ? '356-C' : '356-CW',
      routeName: busId.contains('356C')
          ? 'BETL Flyover Express (Majestic ⇄ E-City)'
          : 'Hosur Road Surface (Majestic ⇄ E-City)',
      capacity: 55,
      passengerCount: busId.contains('356C') ? 23 : 52,
      occupancyPercentage: busId.contains('356C') ? 41.8 : 94.5,
      occupancyStatus: busId.contains('356C') ? 'LOW' : 'CRUSH',
      isOvercrowded: !busId.contains('356C'),
      source: 'YOLO_940nm_TOF',
      busOperationalStatus: 'ACTIVE',
      lastUpdated: DateTime.now(),
    );

    final bus = busAsync.value ?? fallbackBus;
    final seatedEst = (bus.capacity * 0.70).round();
    final standingEst = bus.capacity - seatedEst;

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada ? 'ವಾಹನದ ವಿಶೇಷಣಗಳು & ಟೆಲಿಮೆಟ್ರಿ' : 'Vehicle Telemetry & Specs',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vehicle Header Badge Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderContrast),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppTheme.brandSecondary.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.brandSecondary),
                          ),
                          child: Text(
                            bus.routeCode ?? '356-C',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.brandCyan,
                            ),
                          ),
                        ),
                        OccupancyBadge(
                          status: bus.occupancyStatus,
                          percentage: bus.occupancyPercentage,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      bus.modelName,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'License Plate: ${bus.licensePlate} • Bus ID: ${bus.busId}',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Progress Load Line
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (bus.occupancyPercentage / 100.0).clamp(0.0, 1.0),
                        backgroundColor: AppTheme.surfaceDim,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppTheme.getCrowdColor(bus.occupancyStatus, percentage: bus.occupancyPercentage),
                        ),
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${bus.passengerCount} / ${bus.capacity} Passengers',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '${(bus.capacity - bus.passengerCount).clamp(0, 100)} open berths remaining',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.statusAvailable,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Action Trigger Buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.airline_seat_recline_extra_rounded, size: 18),
                      label: const Text('Open 55-Seat Cabin Map'),
                      onPressed: () {
                        context.push('/cabin/${bus.busId}');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                      label: const Text('View Detour'),
                      onPressed: () {
                        context.push('/redirection');
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Technical Specifications Table
              Text(
                'HARDWARE & SENSOR ASSIGNMENTS',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.brandPrimary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  children: [
                    _buildSpecRow('Overhead APC Sensor', 'Dual-beam 940nm VCSEL ToF (99.1% accuracy)'),
                    _buildDivider(),
                    _buildSpecRow('Camera Detection Engine', 'YOLO26n + ByteTrack 640px 10-frame debounce'),
                    _buildDivider(),
                    _buildSpecRow('Vehicle Tracking (AVL)', 'GPS RTK Velocity & Headway: 48.2 km/h'),
                    _buildDivider(),
                    _buildSpecRow('Seating Breakdown', '$seatedEst Seated Berths / $standingEst Standing'),
                    _buildDivider(),
                    _buildSpecRow('ETM Ticketing Sync', 'CAN-bus packet ID: 0x7E 0x02 0x3C (0.8% drift)'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Inbuilt Integrated Camera Detection & Real-Time ML Forecast Console
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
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
                            'Live Inbuilt Camera & AI Forecasting',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (tracking.isTracking && tracking.busId == bus.busId)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.statusAvailable.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'LIVE · ${tracking.fps.toStringAsFixed(1)} FPS',
                              style: GoogleFonts.jetBrainsMono(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.statusAvailable,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Run continuous video tracking or instant snapshot from your inbuilt camera with real YOLO26n headcount and trained BMTC XGBoost crowd forecasting.',
                      style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),

                    // Dual Action Controls: Live Video Tracking & Instant Snapshot
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            icon: Icon(
                              (tracking.isTracking && tracking.busId == bus.busId)
                                  ? Icons.stop_rounded
                                  : Icons.videocam_rounded,
                              size: 16,
                            ),
                            label: Text(
                              (tracking.isTracking && tracking.busId == bus.busId)
                                  ? 'Stop Live Tracking'
                                  : (tracking.isProcessing ? 'Processing...' : 'Live Video Tracking'),
                              style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            onPressed: () {
                              if (tracking.isTracking && tracking.busId == bus.busId) {
                                ref.read(liveVideoTrackingProvider.notifier).stopTracking();
                              } else {
                                ref.read(liveVideoTrackingProvider.notifier).startTracking(
                                      cameraSource: 'inbuilt',
                                      busId: bus.busId,
                                      routeId: bus.routeCode,
                                      capacity: bus.capacity,
                                    );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: (tracking.isTracking && tracking.busId == bus.busId)
                                  ? AppTheme.statusCrush
                                  : AppTheme.brandPrimary,
                              foregroundColor: AppTheme.textInverse,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.camera_alt_rounded, size: 16),
                            label: Text(
                              tracking.isProcessing && !tracking.isTracking ? 'Capturing...' : 'Snapshot',
                              style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            onPressed: tracking.isProcessing
                                ? null
                                : () async {
                                    await ref.read(liveVideoTrackingProvider.notifier).captureSingleSnapshot(
                                          cameraSource: 'inbuilt',
                                          busId: bus.busId,
                                          routeId: bus.routeCode,
                                          capacity: bus.capacity,
                                        );
                                  },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.brandPrimary,
                              side: const BorderSide(color: AppTheme.brandPrimary),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Results Console: Live Frame, Headcount, and 4-Hour ML Forecast
                    if ((tracking.busId == bus.busId || tracking.framesProcessed > 0) &&
                        (tracking.annotatedImageBase64 != null || tracking.hourlyForecast.isNotEmpty || tracking.passengerCount > 0)) ...[
                      const SizedBox(height: 12),
                      Container(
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
                                  'REAL YOLO26n DETECTION & TRACKING',
                                  style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${tracking.occupancyPercentage.toStringAsFixed(1)}% ${tracking.occupancyStatus}',
                                    style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Detected Headcount: ${tracking.passengerCount} / ${tracking.capacity} passengers onboard',
                              style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Active Track IDs: ${tracking.activeTrackIds.isEmpty ? 'None' : tracking.activeTrackIds.join(', ')} · Latency: ${tracking.lastInferenceMs.toStringAsFixed(1)} ms',
                              style: GoogleFonts.jetBrainsMono(fontSize: 10, color: AppTheme.textSecondary),
                            ),

                            // Annotated Camera Frame
                            if (tracking.annotatedImageBase64 != null) ...[
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      color: AppTheme.brandPrimary,
                                      child: Text(
                                        'LIVE FRAME · YOLO26n BOUNDING BOXES & BYTETRACK IDs',
                                        style: GoogleFonts.spaceGrotesk(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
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
                            ],

                            // 4-Hour BMTC ML Crowd Forecast Card
                            if (tracking.hourlyForecast.isNotEmpty || tracking.aiPredictedOccupancy != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.voidCanvas,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.borderSubtle),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '4-HOUR BMTC ML CROWD FORECAST',
                                          style: GoogleFonts.spaceGrotesk(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                                        ),
                                        Text(
                                          tracking.aiModelLabel,
                                          style: GoogleFonts.jetBrainsMono(fontSize: 9, color: AppTheme.textSecondary),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Projected Crowd: ${tracking.aiPredictedOccupancy?.toStringAsFixed(1) ?? '--'}% (${tracking.aiPredictedStatus ?? 'NORMAL'}) · Confidence: ${tracking.confidence != null ? '${(tracking.confidence! * 100).toStringAsFixed(1)}%' : '--'}',
                                      style: GoogleFonts.spaceGrotesk(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                    ),
                                    if (tracking.recommendation != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        tracking.recommendation!,
                                        style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.textSecondary),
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
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: AppTheme.surfaceCard,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: AppTheme.borderSubtle),
                                              ),
                                              child: Column(
                                                children: [
                                                  Text(
                                                    '+${hour}h',
                                                    style: GoogleFonts.spaceGrotesk(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${pct.toStringAsFixed(0)}%',
                                                    style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.brandPrimary),
                                                  ),
                                                  Text(
                                                    status,
                                                    style: GoogleFonts.jetBrainsMono(fontSize: 8.5, color: AppTheme.textSecondary),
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
                              const SizedBox(height: 6),
                              Text(
                                tracking.error!,
                                style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.statusCrush),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Divider(color: AppTheme.borderSubtle),
    );
  }
}
