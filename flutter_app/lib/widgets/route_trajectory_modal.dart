import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Modal displaying the live stop-by-stop trajectory stepper HUD
void showRouteTrajectoryModal(
  BuildContext context, {
  required String busId,
  VoidCallback? onFocusMap,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _RouteTrajectorySheet(
      busId: busId,
      onFocusMap: onFocusMap,
    ),
  );
}

class _RouteTrajectorySheet extends ConsumerWidget {
  final String busId;
  final VoidCallback? onFocusMap;

  const _RouteTrajectorySheet({
    required this.busId,
    this.onFocusMap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trajectory = ref.watch(routeTrajectoryProvider(busId));

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.brandCyan, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppTheme.borderContrast,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header with Speed & Corridor Info
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.brandSecondary.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppTheme.brandSecondary),
                        ),
                        child: Text(
                          trajectory.routeCode,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandCyan,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'LIVE ROUTE TRAJECTORY',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    trajectory.corridorTitle,
                    style: GoogleFonts.dmSans(
                      fontSize: 10.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.voidCanvas,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.speed_rounded,
                        size: 14, color: AppTheme.brandCyan),
                    const SizedBox(width: 4),
                    Text(
                      '${trajectory.currentSpeedKmH} km/h',
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress Ratio Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.voidCanvas,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Stop ${trajectory.completedStops} of ${trajectory.totalStops} Completed',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                Text(
                  '${((trajectory.completedStops / trajectory.totalStops) * 100).round()}% Route Traversed',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Vertical Station Stepper
          Expanded(
            child: ListView.builder(
              itemCount: trajectory.stages.length,
              itemBuilder: (context, idx) {
                final stage = trajectory.stages[idx];
                final isLast = idx == trajectory.stages.length - 1;

                Color dotColor = AppTheme.borderContrast;
                if (stage.isPassed) dotColor = AppTheme.textMuted;
                if (stage.isCurrent) dotColor = AppTheme.brandCyan;

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Stepper Spine
                      Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: stage.isCurrent
                                  ? AppTheme.brandCyan
                                  : AppTheme.surfaceCard,
                              border: Border.all(
                                color: dotColor,
                                width: stage.isCurrent ? 2 : 1.5,
                              ),
                            ),
                            child: stage.isPassed
                                ? const Center(
                                    child: Icon(Icons.check,
                                        size: 8, color: AppTheme.textMuted),
                                  )
                                : null,
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                color: stage.isPassed
                                    ? AppTheme.borderSubtle
                                    : AppTheme.borderContrast,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),

                      // Stage Info
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      stage.stageName,
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 12.5,
                                        fontWeight: stage.isCurrent
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: stage.isCurrent
                                            ? AppTheme.brandCyan
                                            : (stage.isPassed
                                                ? AppTheme.textMuted
                                                : AppTheme.textPrimary),
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  if (stage.isInterchange)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brandSecondary
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                            color: AppTheme.brandSecondary),
                                      ),
                                      child: Text(
                                        'HUB',
                                        style: GoogleFonts.jetBrainsMono(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.brandSecondary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    stage.stageEta,
                                    style: GoogleFonts.jetBrainsMono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: stage.isCurrent
                                          ? AppTheme.statusAvailable
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                  if (!stage.isPassed)
                                    Text(
                                      'Pax: +${stage.passengerInflow} / -${stage.passengerOutflow} (${stage.predictedOccupancyPct.round()}%)',
                                      style: GoogleFonts.jetBrainsMono(
                                        fontSize: 9.5,
                                        color: AppTheme.getCrowdColor(
                                          null,
                                          percentage:
                                              stage.predictedOccupancyPct,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Bottom Action Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.center_focus_strong_rounded, size: 16),
              label: const Text('FOCUS ROUTE ON RADAR MAP'),
              onPressed: () {
                Navigator.pop(context);
                if (onFocusMap != null) onFocusMap!();
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppTheme.brandCyan),
                foregroundColor: AppTheme.brandCyan,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
