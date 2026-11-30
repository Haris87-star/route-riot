import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Modal to configure and activate a real-time Crowd Alarm & Boarding Window
void showCrowdAlarmConfigModal(
  BuildContext context, {
  required String routeCode,
  required String stopName,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _CrowdAlarmConfigSheet(
      routeCode: routeCode,
      stopName: stopName,
    ),
  );
}

class _CrowdAlarmConfigSheet extends ConsumerStatefulWidget {
  final String routeCode;
  final String stopName;

  const _CrowdAlarmConfigSheet({
    required this.routeCode,
    required this.stopName,
  });

  @override
  ConsumerState<_CrowdAlarmConfigSheet> createState() =>
      _CrowdAlarmConfigSheetState();
}

class _CrowdAlarmConfigSheetState
    extends ConsumerState<_CrowdAlarmConfigSheet> {
  double _threshold = 60.0;
  int _leadMinutes = 5;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppTheme.borderContrast,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.brandPrimary),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppTheme.brandPrimary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SET CROWD ALARM & BOARDING WINDOW',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      '${widget.routeCode} • ${widget.stopName}',
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Occupancy Threshold Slider
          Text(
            'ALERT WHEN OCCUPANCY DROPS BELOW:',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppTheme.textMuted,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Max Load Threshold',
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                '${_threshold.round()}% Pax Load',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.statusAvailable,
                ),
              ),
            ],
          ),
          Slider(
            value: _threshold,
            min: 30,
            max: 85,
            divisions: 11,
            activeColor: AppTheme.brandPrimary,
            inactiveColor: AppTheme.voidCanvas,
            onChanged: (val) => setState(() => _threshold = val),
          ),
          const SizedBox(height: 14),

          // Walking Lead Time Selector
          Text(
            'WALKING LEAD TIME TO BOARDING BAY:',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppTheme.textMuted,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [3, 5, 8, 12].map((mins) {
              final isSel = _leadMinutes == mins;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    onTap: () => setState(() => _leadMinutes = mins),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSel
                            ? AppTheme.brandCyan.withValues(alpha: 0.15)
                            : AppTheme.voidCanvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSel
                              ? AppTheme.brandCyan
                              : AppTheme.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '${mins}m walk',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isSel
                                ? AppTheme.brandCyan
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          // Action Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.alarm_on_rounded, size: 18),
              label: const Text('ACTIVATE CROWD MONITOR'),
              onPressed: () {
                ref.read(crowdAlarmProvider.notifier).addAlarm(
                      routeCode: widget.routeCode,
                      stopName: widget.stopName,
                      thresholdPct: _threshold,
                      walkingLeadMins: _leadMinutes,
                    );
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppTheme.surfaceCard,
                    content: Text(
                      'Crowd alarm activated for ${widget.routeCode} (< ${_threshold.round()}% load)',
                      style: GoogleFonts.spaceGrotesk(
                        color: AppTheme.statusAvailable,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandPrimary,
                foregroundColor: AppTheme.textInverse,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating Banner displaying triggered or active crowd alerts
class CrowdAlarmActiveBanner extends ConsumerWidget {
  const CrowdAlarmActiveBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(crowdAlarmProvider);
    final triggered = alarms.where((a) => a.isTriggered).toList();

    if (triggered.isEmpty) return const SizedBox.shrink();

    final active = triggered.first;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.statusAvailable, width: 1.2),
        boxShadow: const [],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.statusAvailable.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.directions_bus_rounded,
              size: 18,
              color: AppTheme.statusAvailable,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'BOARDING WINDOW ACTIVE: ${active.routeCode}',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.statusAvailable,
                        letterSpacing: -0.3,
                      ),
                    ),
                    InkWell(
                      onTap: () => ref
                          .read(crowdAlarmProvider.notifier)
                          .dismissTriggered(active.id),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  active.triggeredMessage ??
                      'Optimal low-crowd unit approaching! Ready to walk.',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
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
