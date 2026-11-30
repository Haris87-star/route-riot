import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Clean, human-friendly summary of live bus camera detection and crowd forecast
class LiveDetectionStatusCard extends ConsumerStatefulWidget {
  const LiveDetectionStatusCard({super.key});

  @override
  ConsumerState<LiveDetectionStatusCard> createState() =>
      _LiveDetectionStatusCardState();
}

class _LiveDetectionStatusCardState
    extends ConsumerState<LiveDetectionStatusCard> {
  bool _showLiveCameraImage = false;

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final liveDetAsync = ref.watch(latestLiveDetectionProvider);
    final tracking = ref.watch(liveVideoTrackingProvider);
    final predAsync = ref.watch(
      predictionProvider(const PredictionParams(
        busId: 'BMTC_356C_VAJRA',
        routeId: '356C',
        horizonHours: 4,
      )),
    );

    final liveDet = liveDetAsync.valueOrNull ?? const {};
    final bool hasRemoteLive = liveDet['has_live_detection'] == true;
    final bool isTrackingLocal =
        tracking.isTracking || tracking.framesProcessed > 0;
    final bool isLiveActive = isTrackingLocal || hasRemoteLive;

    // Resolve Passenger Count & Occupancy
    final int paxCount = isTrackingLocal
        ? tracking.passengerCount
        : (hasRemoteLive
            ? (liveDet['passenger_count'] as num?)?.toInt() ?? 0
            : 0);
    final int capacity = isTrackingLocal
        ? tracking.capacity
        : (hasRemoteLive ? (liveDet['capacity'] as num?)?.toInt() ?? 50 : 50);
    final double occPct = isTrackingLocal
        ? tracking.occupancyPercentage
        : (hasRemoteLive
            ? (liveDet['occupancy_percentage'] as num?)?.toDouble() ?? 0.0
            : 0.0);
    final String occStatus = isTrackingLocal
        ? tracking.occupancyStatus
        : (hasRemoteLive
            ? (liveDet['occupancy_status']?.toString() ?? 'LOW')
            : 'LOW');
    final String activeBusId = isTrackingLocal
        ? (tracking.busId ?? 'LIVE_BUS')
        : (hasRemoteLive
            ? (liveDet['bus_id']?.toString() ?? 'RR_BUS_01')
            : 'BMTC 356C');
    final String activeRoute = isTrackingLocal
        ? (tracking.routeId ?? '356C')
        : (hasRemoteLive
            ? (liveDet['route_id']?.toString() ?? '356C')
            : '356C');
    final String? annotatedBase64 = isTrackingLocal
        ? tracking.annotatedImageBase64
        : (hasRemoteLive
            ? liveDet['annotated_image_base64']?.toString()
            : null);

    // Resolve ML Crowd Prediction
    final Map<String, dynamic>? remotePred =
        hasRemoteLive && liveDet['prediction'] is Map
            ? liveDet['prediction'] as Map<String, dynamic>
            : null;
    final double? predictedPct = isTrackingLocal
        ? tracking.aiPredictedOccupancy
        : (remotePred != null
            ? (remotePred['predicted_occupancy_percentage'] as num?)?.toDouble()
            : predAsync.valueOrNull?.predictedOccupancyPercentage);
    final String predictedStatus = isTrackingLocal
        ? (tracking.aiPredictedStatus ?? 'NORMAL')
        : (remotePred != null
            ? (remotePred['predicted_status']?.toString() ?? 'NORMAL')
            : (predAsync.valueOrNull?.predictedStatus ?? 'NORMAL'));
    final String modelLabel = isTrackingLocal
        ? tracking.aiModelLabel
        : (remotePred != null
            ? (remotePred['model_version']?.toString() ??
                'RouteRiot-BMTC-XGBOOST-v1.1')
            : (predAsync.valueOrNull?.modelVersion ?? 'BMTC XGBoost v1.1'));

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLiveActive ? AppTheme.brandPrimary : AppTheme.borderSubtle,
          width: isLiveActive ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isLiveActive
                        ? Icons.videocam_rounded
                        : Icons.sensors_rounded,
                    size: 18,
                    color: isLiveActive
                        ? AppTheme.statusAvailable
                        : AppTheme.brandPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isLiveActive
                        ? (isKannada
                            ? 'ಲೈವ್ ಬಸ್ ವೀಡಿಯೊ ಮತ್ತು ಜನಸಂದಣಿ ಅಪ್‌ಡೇಟ್ಸ್'
                            : 'Live bus video & crowd updates')
                        : (isKannada
                            ? 'ಲೈವ್ ಬಸ್ ಅಪ್‌ಡೇಟ್ಸ್'
                            : 'Live bus updates'),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  if (isLiveActive)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.statusAvailable.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: AppTheme.statusAvailable
                                .withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppTheme.statusAvailable,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isKannada ? 'ಲೈವ್ ಸಿಂಕ್' : 'LIVE SYNCED',
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.statusAvailable,
                            ),
                          ),
                        ],
                      ),
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      ref.invalidate(latestLiveDetectionProvider);
                      ref.invalidate(
                        predictionProvider(const PredictionParams(
                          busId: 'BMTC_356C_VAJRA',
                          routeId: '356C',
                          horizonHours: 4,
                        )),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: AppTheme.voidCanvas,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: const Icon(Icons.refresh_rounded,
                          size: 16, color: AppTheme.brandPrimary),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Two-Column Data Display: YOLO Camera + XGBoost Demand Forecast
          Row(
            children: [
              // Column 1: Live YOLO26n Passenger Headcount
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isLiveActive
                        ? AppTheme.brandPrimary.withValues(alpha: 0.05)
                        : AppTheme.surfaceDim,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isLiveActive
                          ? AppTheme.brandPrimary.withValues(alpha: 0.3)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isLiveActive
                                ? (isKannada
                                    ? '● ಲೈವ್ ಕ್ಯಾಮೆರಾ'
                                    : '● Live camera')
                                : (isKannada ? 'ಬಸ್ ಕ್ಯಾಮೆರಾ' : 'Bus camera'),
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              fontWeight: isLiveActive
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isLiveActive
                                  ? AppTheme.brandPrimary
                                  : AppTheme.textMuted,
                            ),
                          ),
                          Text(
                            activeBusId.replaceAll('BMTC_', ''),
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isLiveActive
                            ? (isKannada
                                ? '$paxCount / $capacity ಪ್ರಯಾಣಿಕರು'
                                : '$paxCount / $capacity on board')
                            : (isKannada
                                ? 'ಕ್ಯಾಮೆರಾ ಸಕ್ರಿಯವಾಗಿಲ್ಲ'
                                : 'No camera active'),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: isLiveActive
                              ? AppTheme.brandPrimary
                              : AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isLiveActive
                            ? (isKannada
                                ? '${occPct.toStringAsFixed(1)}% ಭರ್ತಿ · $occStatus'
                                : '${occPct.toStringAsFixed(1)}% full · $occStatus')
                            : (isKannada
                                ? 'ಫೋನ್ 2 ನಲ್ಲಿ ಕ್ಯಾಮೆರಾ ಪ್ರಾರಂಭಿಸಿ'
                                : 'Start camera on Phone 2'),
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Column 2: 4-Hour XGBoost Crowd Demand Forecast
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isLiveActive
                        ? AppTheme.brandPrimary.withValues(alpha: 0.05)
                        : AppTheme.surfaceDim,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isLiveActive
                          ? AppTheme.brandPrimary.withValues(alpha: 0.3)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Expected crowd',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          Text(
                            'Route $activeRoute',
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        predictedPct != null
                            ? '${predictedPct.toStringAsFixed(0)}% full'
                            : (isLiveActive
                                ? '${occPct.toStringAsFixed(0)}% full'
                                : 'Available'),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: isLiveActive
                              ? AppTheme.brandPrimary
                              : AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$predictedStatus · $modelLabel',
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Live Camera Snapshot / Frame Preview Toggle (when Phone 2 is transmitting)
          if (annotatedBase64 != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () =>
                  setState(() => _showLiveCameraImage = !_showLiveCameraImage),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDim,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.remove_red_eye_rounded,
                            size: 14, color: AppTheme.brandPrimary),
                        const SizedBox(width: 6),
                        Text(
                          _showLiveCameraImage
                              ? 'Hide live camera frame'
                              : 'View live camera frame from Phone 2',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandPrimary,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      _showLiveCameraImage
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: AppTheme.brandPrimary,
                    ),
                  ],
                ),
              ),
            ),
            if (_showLiveCameraImage) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  base64Decode(annotatedBase64.split(',').last),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  gaplessPlayback: true,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
