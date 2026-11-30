import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../models/route_model.dart';
import '../providers/transit_provider.dart';
import '../widgets/vehicle_card.dart';

/// Screen 8: Route & Stop Sequence Itinerary
/// Shows route details, sequential stops along the corridor, and active assigned buses.
class RouteDetailScreen extends ConsumerWidget {
  final String routeId;

  const RouteDetailScreen({super.key, required this.routeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    final routesAsync = ref.watch(routesProvider);
    final fleetAsync = ref.watch(fleetStatusProvider);

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada ? 'ಮಾರ್ಗ ವಿವರ' : 'Corridor Itinerary',
          style: GoogleFonts.spaceGrotesk(
            letterSpacing: -0.5,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: routesAsync.when(
          data: (routes) {
            final route = routes.firstWhere(
              (r) =>
                  r.id.toString() == routeId ||
                  r.code.toLowerCase() == routeId.toLowerCase(),
              orElse: () => routes.first,
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Corridor Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.brandPrimary.withOpacity(0.15),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.brandSecondary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                route.code,
                                style: GoogleFonts.dmSans(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isKannada
                                    ? '${route.totalStops} ನಿಲ್ದಾಣಗಳು'
                                    : '${route.totalStops} Stops',
                                style: GoogleFonts.dmSans(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          route.name,
                          style: GoogleFonts.spaceGrotesk(
                            letterSpacing: -0.5,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${route.startStop} ➔ ${route.endStop}',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Active Buses Section
                  Text(
                    isKannada ? 'ಸಕ್ರಿಯ ವಾಹನಗಳು' : 'Active Operating Vehicles',
                    style: GoogleFonts.spaceGrotesk(
                      letterSpacing: -0.5,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  fleetAsync.when(
                    data: (fleet) {
                      final assignedBuses = fleet.where((b) {
                        return (b.routeCode ?? '').toUpperCase() ==
                            route.code.toUpperCase();
                      }).toList();

                      if (assignedBuses.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Text(
                            'No vehicles currently transmitting GPS/camera telemetry on Route ${route.code}.',
                            style: GoogleFonts.dmSans(
                                fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        );
                      }

                      return Column(
                        children: assignedBuses.map((bus) {
                          return VehicleCard(
                            bus: bus,
                            onTap: () =>
                                context.push('/occupancy/${bus.busId}'),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 24),

                  // Stop Itinerary Timeline
                  Text(
                    'Sequential Transit Stops',
                    style: GoogleFonts.spaceGrotesk(
                      letterSpacing: -0.5,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),

                  _buildStopTimeline(route),
                ],
              ),
            );
          },
          loading: () =>
              const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          error: (err, _) =>
              Center(child: Text('Error: $err', style: GoogleFonts.dmSans())),
        ),
      ),
    );
  }

  Widget _buildStopTimeline(RouteModel route) {
    final stops = route.intermediateStops.isNotEmpty
        ? route.intermediateStops
        : [
            route.startStop,
            'Central Commercial Junction',
            'Transit Terminal Interchange',
            'Suburban Hub Cross',
            'Metro Connecting Plaza',
            route.endStop,
          ];

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stops.length,
      itemBuilder: (context, index) {
        final isFirst = index == 0;
        final isLast = index == stops.length - 1;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline Rail
            Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: isFirst || isLast
                        ? AppTheme.brandPrimary
                        : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.brandPrimary,
                      width: 2.5,
                    ),
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 42,
                    color: AppTheme.borderSubtle,
                  ),
              ],
            ),
            const SizedBox(width: 14),

            // Stop Label
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 0, bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stops[index],
                      style: GoogleFonts.dmSans(
                        fontSize: 14,
                        fontWeight: isFirst || isLast
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    if (isFirst)
                      Text(
                        'Origin Terminal',
                        style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.brandSecondary,
                            fontWeight: FontWeight.w600),
                      ),
                    if (isLast)
                      Text(
                        'Destination Terminal',
                        style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.statusAvailable,
                            fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
