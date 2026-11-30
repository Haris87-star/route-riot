import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import 'demo_state.dart';

class DemoHubNode {
  final String id;
  final String name;
  final String kannadaName;
  final double x;
  final double y;
  final bool isInterchange;

  const DemoHubNode({
    required this.id,
    required this.name,
    required this.kannadaName,
    required this.x,
    required this.y,
    this.isInterchange = false,
  });
}

const List<DemoHubNode> demoHubs = [
  DemoHubNode(id: 'MAJ', name: 'Majestic KBS', kannadaName: 'ಮೆಜೆಸ್ಟಿಕ್ ಕೆಬಿಎಸ್', x: 0.38, y: 0.26, isInterchange: true),
  DemoHubNode(id: 'HEB', name: 'Hebbal', kannadaName: 'ಹೆಬ್ಬಾಳ', x: 0.38, y: 0.12, isInterchange: true),
  DemoHubNode(id: 'ITPL', name: 'ITPL Whitefield', kannadaName: 'ಐಟಿಪಿಎಲ್ ವೈಟ್‌ಫೀಲ್ಡ್', x: 0.82, y: 0.28, isInterchange: true),
  DemoHubNode(id: 'CSB', name: 'Central Silk Board', kannadaName: 'ಸೆಂಟ್ರಲ್ ಸಿಲ್ಕ್ ಬೋರ್ಡ್', x: 0.55, y: 0.56, isInterchange: true),
  DemoHubNode(id: 'EC', name: 'Electronic City', kannadaName: 'ಎಲೆಕ್ಟ್ರಾನಿಕ್ ಸಿಟಿ', x: 0.72, y: 0.80, isInterchange: true),
  DemoHubNode(id: 'BNG', name: 'Bannerghatta', kannadaName: 'ಬನ್ನೇರುಘಟ್ಟ', x: 0.42, y: 0.82),
];

class OfflineTransitRadarView extends ConsumerWidget {
  const OfflineTransitRadarView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoState = ref.watch(demoEngineProvider);
    final isKannada = demoState.isKannada;

    return Column(
      children: [
        // Map Radar Header Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppTheme.surfaceCard,
          child: Row(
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
                  const SizedBox(width: 8),
                  Text(
                    isKannada ? 'ಆಫ್‌ಲೈನ್ ವೆಕ್ಟರ್ ಟ್ರಾನ್ಸಿಟ್ ರೇಡಾರ್' : 'OFFLINE VECTOR TRANSIT RADAR',
                    style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isKannada ? 'ಶೂನ್ಯ ಇಂಟರ್ನೆಟ್ ಅಗತ್ಯವಿದೆ' : '100% Offline (Zero Tiles Req.)',
                  style: GoogleFonts.spaceGrotesk(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppTheme.brandPrimary),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppTheme.borderSubtle),

        // Interactive Radar Canvas
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                onTapUp: (details) {
                  _handleTap(details.localPosition, constraints.biggest, demoState.buses, ref);
                },
                child: CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: OfflineTransitNetworkPainter(
                    buses: demoState.buses,
                    selectedBusId: demoState.selectedBusId,
                    redirectionActive: demoState.redirectionActive,
                    simStep: demoState.simStep,
                    isKannada: isKannada,
                  ),
                ),
              );
            },
          ),
        ),

        // Selected bus bottom drawer card
        if (demoState.selectedBusId != null) ...[
          _buildSelectedBusCard(context, ref, demoState),
        ],
      ],
    );
  }

  void _handleTap(Offset tapPos, Size size, List<DemoBus> buses, WidgetRef ref) {
    for (final bus in buses) {
      final bx = bus.x * size.width;
      final by = bus.y * size.height;
      final dist = (tapPos - Offset(bx, by)).distance;
      if (dist <= 28) {
        ref.read(demoEngineProvider.notifier).selectBus(bus.busId);
        return;
      }
    }
    // Deselect if tapped elsewhere
    ref.read(demoEngineProvider.notifier).selectBus(null);
  }

  Widget _buildSelectedBusCard(BuildContext context, WidgetRef ref, DemoState state) {
    final bus = state.buses.firstWhere(
      (b) => b.busId == state.selectedBusId,
      orElse: () => state.buses.first,
    );
    final isKannada = state.isKannada;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        border: const Border(top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      bus.routeCode,
                      style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    bus.licensePlate,
                    style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: getCrowdColor(bus.crowdStatus).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${bus.occupancyPercentage}% ${bus.crowdStatus}',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: getCrowdColor(bus.crowdStatus),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            bus.corridorName,
            style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            '${isKannada ? 'ಪ್ರಸ್ತುತ ನಿಲ್ದಾಣ' : 'Current'}: ${bus.currentStop} → ${isKannada ? 'ಮುಂದಿನ ನಿಲ್ದಾಣ' : 'Next'}: ${bus.nextStop}',
            style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${isKannada ? 'ಪ್ರಯಾಣಿಕರು' : 'Load'}: ${bus.passengerCount} / ${bus.capacity} seats',
                style: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.brandCyan),
              ),
              Text(
                '${isKannada ? 'ವೇಗ' : 'Speed'}: ${bus.speedKmh.toStringAsFixed(1)} km/h',
                style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ),
          if (bus.occupancyPercentage >= 75 && bus.alternativeRouteCode != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.statusAvailable.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppTheme.statusAvailable.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.alt_route_rounded, size: 16, color: AppTheme.statusAvailable),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${isKannada ? 'ಪರ್ಯಾಯ ಮಾರ್ಗ' : 'Recommended Bypass'}: ${bus.alternativeRouteCode} • ${bus.alternativeBenefit}',
                      style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Color getCrowdColor(String status) {
    switch (status) {
      case 'LOW':
        return AppTheme.statusAvailable;
      case 'MODERATE':
        return AppTheme.statusModerate;
      case 'HIGH':
        return AppTheme.statusCrush;
      case 'CRUSH':
        return const Color(0xffb91c1c);
      default:
        return AppTheme.textMuted;
    }
  }
}

class OfflineTransitNetworkPainter extends CustomPainter {
  final List<DemoBus> buses;
  final String? selectedBusId;
  final bool redirectionActive;
  final int simStep;
  final bool isKannada;

  OfflineTransitNetworkPainter({
    required this.buses,
    required this.selectedBusId,
    required this.redirectionActive,
    required this.simStep,
    required this.isKannada,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xfff8fafc);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    _drawGridAndRings(canvas, size);
    _drawCorridors(canvas, size);
    _drawHubNodes(canvas, size);
    _drawBuses(canvas, size);
  }

  void _drawGridAndRings(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xffe2e8f0)
      ..strokeWidth = 0.5;

    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Concentric schematic radar rings centered on Silk Board (0.55, 0.56)
    final center = Offset(0.55 * size.width, 0.56 * size.height);
    final ringPaint = Paint()
      ..color = const Color(0xffcbd5e1).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double r = 60; r <= 240; r += 60) {
      canvas.drawCircle(center, r, ringPaint);
    }
  }

  void _drawCorridors(Canvas canvas, Size size) {
    final corridorPaint = Paint()
      ..color = const Color(0xff94a3b8)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final maj = Offset(0.38 * size.width, 0.26 * size.height);
    final csb = Offset(0.55 * size.width, 0.56 * size.height);
    final ec = Offset(0.72 * size.width, 0.80 * size.height);
    final heb = Offset(0.38 * size.width, 0.12 * size.height);
    final itpl = Offset(0.82 * size.width, 0.28 * size.height);
    final bng = Offset(0.42 * size.width, 0.82 * size.height);

    // 1. Majestic - Silk Board - Electronic City (BETL Corridor)
    canvas.drawLine(maj, csb, corridorPaint);
    canvas.drawLine(csb, ec, corridorPaint);

    // 2. Hebbal - Silk Board (Outer Ring Road Trunk)
    canvas.drawLine(heb, maj, corridorPaint);
    canvas.drawLine(heb, csb, corridorPaint);

    // 3. Majestic - ITPL Whitefield
    canvas.drawLine(maj, itpl, corridorPaint);

    // 4. Silk Board - Bannerghatta
    canvas.drawLine(csb, bng, corridorPaint);

    // If redirection active, highlight bypass elevated flyover in bright teal
    if (redirectionActive) {
      final bypassPaint = Paint()
        ..color = AppTheme.statusAvailable
        ..strokeWidth = 4.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      // Draw elevated curve bypassing Silk Board directly to Electronic City
      final path = Path();
      path.moveTo(maj.dx, maj.dy);
      path.quadraticBezierTo(size.width * 0.70, size.height * 0.50, ec.dx, ec.dy);
      canvas.drawPath(path, bypassPaint);
    }
  }

  void _drawHubNodes(Canvas canvas, Size size) {
    for (final hub in demoHubs) {
      final pos = Offset(hub.x * size.width, hub.y * size.height);

      // Outer ring
      final outerPaint = Paint()
        ..color = AppTheme.brandPrimary.withValues(alpha: 0.2)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pos, 10, outerPaint);

      // Inner hub node
      final hubPaint = Paint()
        ..color = hub.isInterchange ? AppTheme.brandPrimary : const Color(0xff475569)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pos, 5.5, hubPaint);

      // Label text
      final label = isKannada ? hub.kannadaName : hub.name;
      final textSpan = TextSpan(
        text: label,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          fontFamily: GoogleFonts.dmSans().fontFamily,
          backgroundColor: Colors.white.withValues(alpha: 0.85),
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(pos.dx + 10, pos.dy - 6));
    }
  }

  void _drawBuses(Canvas canvas, Size size) {
    for (final bus in buses) {
      final pos = Offset(bus.x * size.width, bus.y * size.height);
      final isSelected = bus.busId == selectedBusId;
      final color = OfflineTransitRadarView.getCrowdColor(bus.crowdStatus);

      // Animated pulse ring
      final pulseRadius = 12.0 + (math.sin(simStep * 0.8) * 3.0);
      final pulsePaint = Paint()
        ..color = color.withValues(alpha: isSelected ? 0.45 : 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.5 : 1.5;
      canvas.drawCircle(pos, pulseRadius, pulsePaint);

      // Main Bus Pin
      final pinPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pos, isSelected ? 8.5 : 6.5, pinPaint);

      // White dot in center
      final dotPaint = Paint()..color = Colors.white;
      canvas.drawCircle(pos, 2.5, dotPaint);

      // Badge over bus (Route + Crowd)
      final badgeText = '${bus.routeCode} (${bus.occupancyPercentage}%)';
      final span = TextSpan(
        text: badgeText,
        style: TextStyle(
          color: Colors.white,
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          fontFamily: GoogleFonts.spaceGrotesk().fontFamily,
        ),
      );
      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
      )..layout();

      final badgeRect = Rect.fromCenter(
        center: Offset(pos.dx, pos.dy - 16),
        width: painter.width + 8,
        height: painter.height + 4,
      );
      final badgePaint = Paint()
        ..color = isSelected ? AppTheme.brandPrimary : color.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)), badgePaint);
      painter.paint(canvas, Offset(badgeRect.left + 4, badgeRect.top + 2));
    }
  }

  @override
  bool shouldRepaint(covariant OfflineTransitNetworkPainter oldDelegate) {
    return oldDelegate.simStep != simStep ||
        oldDelegate.selectedBusId != selectedBusId ||
        oldDelegate.redirectionActive != redirectionActive ||
        oldDelegate.isKannada != isKannada;
  }
}
