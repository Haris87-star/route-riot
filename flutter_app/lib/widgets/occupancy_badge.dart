import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';

/// Semantic pill badge displaying crowd levels with tactical telemetry typography.
class OccupancyBadge extends StatelessWidget {
  final String status;
  final double? percentage;
  final bool compact;
  final String? customLabel;

  const OccupancyBadge({
    super.key,
    required this.status,
    this.percentage,
    this.compact = false,
    this.customLabel,
  });

  @override
  Widget build(BuildContext context) {
    final s = status.toUpperCase();
    final bool isUnavailable = s == 'UNAVAILABLE' || s == 'NO_DATA' || s == 'UNKNOWN' || s == 'OFFLINE';
    final color = AppTheme.getCrowdColor(status, percentage: isUnavailable ? null : percentage);
    final label = customLabel ??
        (isUnavailable
            ? 'UNAVAILABLE'
            : (percentage != null && percentage! > 80
                ? 'CRUSH LOAD'
                : (percentage != null && percentage! < 50
                    ? 'SEATS OPEN'
                    : s)));

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 6 : 7,
            height: compact ? 6 : 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.6),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontSize: compact ? 10 : 11.5,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.4,
            ),
          ),
          if (percentage != null && !isUnavailable) ...[
            const SizedBox(width: 4),
            Text(
              '${percentage!.toStringAsFixed(0)}%',
              style: GoogleFonts.jetBrainsMono(
                fontSize: compact ? 10 : 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
