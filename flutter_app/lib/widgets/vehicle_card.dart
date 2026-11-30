import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../models/bus_status_model.dart';
import '../providers/transit_provider.dart';
import 'occupancy_badge.dart';

/// Cybernetic Real-Time Transit Vehicle Card
/// Features 18px rounded glass panel, vertical load edge strip, Space Grotesk typography,
/// velocity telemetry, ETA, and direct action triggers.
class VehicleCard extends ConsumerWidget {
  final BusStatusModel bus;
  final VoidCallback onTap;
  final VoidCallback? onCabinTap;
  final String? platformBay;
  final int? speedKmh;
  final String? etaMinutes;

  const VehicleCard({
    super.key,
    required this.bus,
    required this.onTap,
    this.onCabinTap,
    this.platformBay,
    this.speedKmh,
    this.etaMinutes,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    final loadColor = AppTheme.getCrowdColor(
      bus.occupancyStatus,
      percentage: bus.occupancyPercentage,
    );
    final speed = speedKmh ?? (bus.occupancyPercentage > 80 ? 6 : 48);
    final eta = etaMinutes ?? (bus.occupancyPercentage > 80 ? '12m' : '4m');
    final bay = platformBay ??
        (bus.routeCode == '356-C'
            ? 'Majestic Bay 4 (Platform 16)'
            : 'Platform 14 (Bay 3)');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle, width: 1),
        boxShadow: AppTheme.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left Load Edge Strip
              Container(
                width: 6,
                color: loadColor,
              ),

              // Main Card Content
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Header: Route Code, Bay, and Occupancy Status
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          bus.routeCode?.contains('C') == true
                                              ? AppTheme.brandSecondary
                                                  .withValues(alpha: 0.2)
                                              : AppTheme.surfaceHigh,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color:
                                            bus.routeCode?.contains('C') == true
                                                ? AppTheme.brandSecondary
                                                : AppTheme.borderContrast,
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      bus.routeCode ?? 'BMTC',
                                      style: GoogleFonts.spaceGrotesk(
                                        color: AppTheme.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    bay,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              OccupancyBadge(
                                status: bus.occupancyStatus,
                                percentage: bus.occupancyPercentage,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Route Name & Headway
                          Text(
                            bus.routeName ?? 'Metro Express Corridor',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 6),

                          // Passenger Load Metrics & Progress Bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isKannada
                                    ? '${bus.passengerCount} / ${bus.capacity} ಪ್ರಯಾಣಿಕರು'
                                    : '${bus.passengerCount} / ${bus.capacity} Passengers',
                                style: GoogleFonts.jetBrainsMono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              Text(
                                bus.occupancyPercentage < 50
                                    ? (isKannada
                                        ? '${bus.capacity - bus.passengerCount} ಖಾಲಿ ಆಸನಗಳು'
                                        : '${bus.capacity - bus.passengerCount} open seats')
                                    : (bus.occupancyPercentage > 80
                                        ? (isKannada
                                            ? 'ಭಾರೀ ಜನಸಂದಣಿ'
                                            : 'CRUSH LOAD')
                                        : (isKannada
                                            ? 'ನಿಂತುಕೊಳ್ಳುವ ಸ್ಥಳ'
                                            : 'Standing room')),
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: loadColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (bus.occupancyPercentage / 100.0)
                                  .clamp(0.0, 1.0),
                              backgroundColor: AppTheme.surfaceDim,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(loadColor),
                              minHeight: 5,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Bottom Telemetry Strip & Actions
                          Row(
                            children: [
                              // Speed Telemetry
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: AppTheme.borderSubtle, width: 1),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.speed_rounded,
                                      size: 13,
                                      color: speed > 30
                                          ? AppTheme.statusAvailable
                                          : AppTheme.statusCrush,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '$speed km/h',
                                      style: GoogleFonts.jetBrainsMono(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),

                              // ETA Pill
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: AppTheme.borderSubtle, width: 1),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.timer_outlined,
                                      size: 13,
                                      color: AppTheme.brandPrimary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'ETA $eta',
                                      style: GoogleFonts.jetBrainsMono(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.brandPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),

                              // Action Button: View Cabin Map
                              InkWell(
                                onTap: onCabinTap ?? onTap,
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AppTheme.brandPrimary
                                          .withValues(alpha: 0.4),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons
                                            .airline_seat_recline_extra_rounded,
                                        size: 13,
                                        color: AppTheme.brandPrimary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isKannada
                                            ? 'ಕ್ಯಾಬಿನ್ ನಕ್ಷೆ'
                                            : 'Cabin Map',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.brandPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
