import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Screen 4: Physical 55-Seat Cabin Map & Occupancy Inspector (/cabin/:busId)
/// Implements interactive 55-seat cabin layout (2x2 grid), seat holding with 90s lock timer,
/// 3-stop trajectory inflow/outflow forecast, and peak load histogram.
class LiveOccupancyScreen extends ConsumerStatefulWidget {
  final String busId;

  const LiveOccupancyScreen({super.key, required this.busId});

  @override
  ConsumerState<LiveOccupancyScreen> createState() => _LiveOccupancyScreenState();
}

class _LiveOccupancyScreenState extends ConsumerState<LiveOccupancyScreen> {
  String _selectedDeck = 'Lower Deck';

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final reservation = ref.watch(seatReservationProvider);
    final reservationNotifier = ref.read(seatReservationProvider.notifier);

    // 55-Seat Grid definitions
    // Rows 1-14 with A, B (Left window/aisle), C, D (Right aisle/window)
    final rows = List.generate(14, (i) => i + 1);

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada ? '55-ಆಸನ ಕ್ಯಾಬಿನ್ ನಕ್ಷೆ • ಆಸನ ಆಯ್ಕೆ' : '55-Seat Cabin Map • Seat Selection',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Cabin Telemetry',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Cabin occupancy refreshed via 940nm ToF sensors'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vehicle Header & ToF Sensor Telemetry
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.brandSecondary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.brandSecondary),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.airline_seat_recline_extra_rounded,
                          color: AppTheme.brandCyan,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '356-C Vajra Express',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: AppTheme.statusAvailable.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '32 OPEN',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.statusAvailable,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Reg: KA-57-EV-0914 • Overhead 940nm ToF: 23 Pax In',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Active Seat Lock Countdown Banner (if seat is held)
              if (reservation.selectedBerth != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: reservation.isConfirmed
                        ? AppTheme.statusAvailable.withValues(alpha: 0.15)
                        : AppTheme.brandPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: reservation.isConfirmed
                          ? AppTheme.statusAvailable
                          : AppTheme.brandPrimary,
                      width: 1.5,
                    ),
                    boxShadow: reservation.isConfirmed ? null : AppTheme.amberGlow,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        reservation.isConfirmed ? Icons.check_circle_rounded : Icons.lock_clock_rounded,
                        color: reservation.isConfirmed ? AppTheme.statusAvailable : AppTheme.brandPrimary,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reservation.isConfirmed
                                  ? 'SEAT CONFIRMED & ADDED TO NAMMA PASS'
                                  : 'BERTH HELD WITH PLATFORM GATE LOCK',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: reservation.isConfirmed
                                    ? AppTheme.statusAvailable
                                    : AppTheme.brandPrimary,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Berth ${reservation.selectedBerth} • ${reservation.selectedDeck} • Window',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!reservation.isConfirmed)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDim,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.brandPrimary),
                          ),
                          child: Text(
                            '${reservation.secondsRemaining}s',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.brandPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // Deck Selector & Legend
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Deck Selector Toggle
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.borderContrast),
                    ),
                    child: Row(
                      children: [
                        _buildDeckTab('Lower Deck'),
                        _buildDeckTab('Upper Deck'),
                      ],
                    ),
                  ),

                  // Seat Color Legend
                  Row(
                    children: [
                      _buildLegendDot(AppTheme.statusAvailable, 'Open'),
                      const SizedBox(width: 8),
                      _buildLegendDot(AppTheme.brandSecondary, 'Hold'),
                      const SizedBox(width: 8),
                      _buildLegendDot(AppTheme.surfaceHigh, 'Occupied'),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // PHYSICAL CABIN GRID (2x2 with Aisle)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderContrast),
                ),
                child: Column(
                  children: [
                    // Front of bus driver icon
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceDim,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.airline_seat_recline_normal_rounded, size: 14, color: AppTheme.textMuted),
                          const SizedBox(width: 6),
                          Text(
                            'FRONT CABIN • DRIVER & ENTRY DOOR',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMuted,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Cabin Rows
                    ...rows.map((row) {
                      final seatA = '${row}A';
                      final seatB = '${row}B';
                      final seatC = '${row}C';
                      final seatD = '${row}D';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Left 2 seats
                            _buildSeatButton(seatA, reservation, reservationNotifier),
                            const SizedBox(width: 6),
                            _buildSeatButton(seatB, reservation, reservationNotifier),

                            // Aisle with row number
                            Container(
                              width: 32,
                              alignment: Alignment.center,
                              child: Text(
                                '$row',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),

                            // Right 2 seats
                            _buildSeatButton(seatC, reservation, reservationNotifier),
                            const SizedBox(width: 6),
                            _buildSeatButton(seatD, reservation, reservationNotifier),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Action Buttons: Hold Berth & Go to Pass
              if (reservation.selectedBerth != null && !reservation.isConfirmed)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      reservationNotifier.confirmReservation();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppTheme.surfaceCard,
                          content: Text(
                            'Berth ${reservation.selectedBerth} locked! Added to Namma Pass.',
                            style: GoogleFonts.spaceGrotesk(
                              color: AppTheme.statusAvailable,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandPrimary,
                      foregroundColor: AppTheme.textInverse,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'Confirm & Lock Berth ${reservation.selectedBerth}',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              if (reservation.isConfirmed)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('View Dynamic Namma Pass (Berth 14A)'),
                    onPressed: () {
                      context.push('/passes');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusAvailable,
                      foregroundColor: AppTheme.textInverse,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // ==========================================
              // 3-STOP TRAJECTORY INFLOW/OUTFLOW FORECAST
              // ==========================================
              Text(
                isKannada ? '3-ನಿಲ್ದಾಣ ಪ್ರಯಾಣಿಕರ ಪ್ರವೇಶ/ನಿರ್ಗಮನ ಮುನ್ಸೂಚನೆ' : '3-Stop Trajectory Forecast',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Predicted crowd flux derived from 6-year BMTC machine learning patterns.',
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  children: [
                    _buildStopForecastItem(
                      stopName: 'Richmond Circle',
                      inflow: '+6 In',
                      outflow: '-2 Out',
                      expectedStatus: 'AVAILABLE',
                      statusColor: AppTheme.statusAvailable,
                    ),
                    const Divider(height: 16, color: AppTheme.borderSubtle),
                    _buildStopForecastItem(
                      stopName: 'Shanthi Nagar Bus Station',
                      inflow: '+4 In',
                      outflow: '-8 Out',
                      expectedStatus: 'AVAILABLE',
                      statusColor: AppTheme.statusAvailable,
                    ),
                    const Divider(height: 16, color: AppTheme.borderSubtle),
                    _buildStopForecastItem(
                      stopName: 'Central Silk Board Flyover Ramp',
                      inflow: '+18 In',
                      outflow: '-3 Out',
                      expectedStatus: 'MODERATE (68%)',
                      statusColor: AppTheme.statusModerate,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Peak Load Histogram vs Live APC
              Container(
                padding: const EdgeInsets.all(14),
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
                        Text(
                          'HOURLY CORRIDOR BOARDING HISTOGRAM',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'LIVE APC: 23 PAX',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandCyan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _buildHistogramBar('07:00', 35, false),
                        _buildHistogramBar('08:00', 78, false),
                        _buildHistogramBar('09:00', 92, true), // Peak hour
                        _buildHistogramBar('10:00', 65, false),
                        _buildHistogramBar('11:00', 42, false),
                        _buildHistogramBar('12:00', 38, false),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeckTab(String deck) {
    final isSelected = deck == _selectedDeck;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedDeck = deck;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.brandPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          deck,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppTheme.textInverse : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 11,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSeatButton(
    String berth,
    SeatReservationState state,
    SeatReservationNotifier notifier,
  ) {
    final isOccupied = state.occupiedBerths.contains(berth);
    final isReserved = state.reservedBerths.contains(berth);
    final isSelected = state.selectedBerth == berth;

    Color seatColor = AppTheme.statusAvailable;
    if (isOccupied) {
      seatColor = AppTheme.surfaceHigh;
    } else if (isReserved) {
      seatColor = AppTheme.brandSecondary;
    } else if (isSelected) {
      seatColor = AppTheme.brandPrimary;
    }

    return InkWell(
      onTap: isOccupied || isReserved
          ? null
          : () {
              notifier.selectSeat(berth, deck: _selectedDeck);
            },
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: seatColor.withValues(alpha: isOccupied ? 0.4 : (isSelected ? 1.0 : 0.2)),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? AppTheme.brandPrimary : seatColor,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected ? AppTheme.amberGlow : null,
        ),
        child: Center(
          child: Text(
            berth,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppTheme.textInverse : (isOccupied ? AppTheme.textMuted : AppTheme.textPrimary),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStopForecastItem({
    required String stopName,
    required String inflow,
    required String outflow,
    required String expectedStatus,
    required Color statusColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stopName,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$inflow • $outflow',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: statusColor.withValues(alpha: 0.4)),
          ),
          child: Text(
            expectedStatus,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistogramBar(String hour, int heightPct, bool isPeak) {
    return Column(
      children: [
        Container(
          width: 24,
          height: (heightPct * 0.7).toDouble(),
          decoration: BoxDecoration(
            color: isPeak ? AppTheme.statusCrush : AppTheme.brandPrimary.withValues(alpha: 0.6),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hour,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}
