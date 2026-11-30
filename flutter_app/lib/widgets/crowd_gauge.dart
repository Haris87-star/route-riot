import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';

/// Interactive visual gauge displaying real-time passenger capacity utilization.
class CrowdGauge extends StatelessWidget {
  final double percentage;
  final int passengerCount;
  final int capacity;
  final double height;

  const CrowdGauge({
    super.key,
    required this.percentage,
    required this.passengerCount,
    required this.capacity,
    this.height = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    final crowdColor = AppTheme.getCrowdColor(null, percentage: percentage);
    final clampedRatio = (percentage / 100.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$passengerCount of $capacity seats & standing',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
            Text(
              '${percentage.toStringAsFixed(1)}%',
              style: GoogleFonts.jetBrainsMono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: crowdColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.surfaceDim,
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(color: AppTheme.borderSubtle, width: 1),
          ),
          child: Stack(
            children: [
              FractionallySizedBox(
                widthFactor: clampedRatio,
                child: Container(
                  decoration: BoxDecoration(
                    color: crowdColor,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
