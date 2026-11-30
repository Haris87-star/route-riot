import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/app_theme.dart';
import '../services/location_service.dart';
import '../providers/transit_provider.dart';
import '../models/transit_unit_model.dart';
import '../widgets/stop_buses_sheet.dart';

/// Comprehensive Bengaluru Bus Stops Directory (118 Stations & Hubs)
/// Displays complete stop details, platforms, connected routes, distance from commuter,
/// and live approaching BMTC buses with YOLO26n + ByteTrack crowd intelligence.
class BusStopsDirectoryScreen extends ConsumerStatefulWidget {
  const BusStopsDirectoryScreen({super.key});

  @override
  ConsumerState<BusStopsDirectoryScreen> createState() => _BusStopsDirectoryScreenState();
}

class _BusStopsDirectoryScreenState extends ConsumerState<BusStopsDirectoryScreen> {
  String _searchQuery = '';
  String _selectedZone = 'ALL';
  final TextEditingController _searchCtrl = TextEditingController();

  static const List<String> _zones = [
    'ALL',
    'CENTRAL',
    'SOUTH',
    'SOUTH-EAST',
    'EAST',
    'NORTH',
    'WEST',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showStopBusesModal(BuildContext context, GeoPoint hub) {
    showStopBusesSheet(
      context,
      stop: hub,
      onTrackStarted: () => context.go('/radar'),
    );
  }

  // Legacy modal preserved only if needed; superseded by showStopBusesSheet
  // ignore: unused_element
  void _legacyStopBusesModal(BuildContext context, GeoPoint hub) {
    final userLoc = ref.read(userLocationProvider);

    final double distFromCommuter = LocationService.calculateDistanceMeters(
      startLatitude: userLoc.latitude,
      startLongitude: userLoc.longitude,
      endLatitude: hub.latitude,
      endLongitude: hub.longitude,
    );
    final int walkingMins = LocationService.estimateWalkingMinutes(distFromCommuter);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, modalRef, _) {
            final allUnits = modalRef.watch(multiModalTransitFleetProvider);
            final telemetryAsync = modalRef.watch(stopLiveTelemetryProvider(hub));
            final stopBuses = getUpcomingBusesForStop(
              hub,
              liveFleet: allUnits,
              stopTelemetry: telemetryAsync.valueOrNull,
            );

            final hubShort = hub.name.split('(').first.trim().toLowerCase();
            final List<TransitUnitModel> matchingUnits = [
              ...stopBuses,
              ...allUnits.where((u) =>
                  u.operator == TransitOperator.bmtc &&
                  !stopBuses.any((sb) => sb.id == u.id || sb.unitCode == u.unitCode) &&
                  (u.stopId == hub.id ||
                      u.routeStops.any((s) => s.toLowerCase().contains(hubShort)) ||
                      u.nextStopOrPlatform.toLowerCase().contains(hubShort))),
            ];

            return Container(
          height: MediaQuery.of(context).size.height * 0.80,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          decoration: const BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: AppTheme.brandPrimary, width: 2.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.borderContrast,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.brandPrimary, width: 1.5),
                    ),
                    child: const Icon(Icons.directions_bus_rounded, color: AppTheme.brandPrimary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                hub.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.brandCyan.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                hub.zone.toUpperCase(),
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.brandCyan,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${hub.landmark} • ${(distFromCommuter / 1000).toStringAsFixed(1)} km away ($walkingMins min walk)',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textSecondary),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Action buttons for this stop
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.my_location_rounded, size: 14),
                      label: const Text('Set as My Location'),
                      onPressed: () {
                        ref.read(userLocationProvider.notifier).setPresetLocation(hub);
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppTheme.surfaceCard,
                            content: Text(
                              'Location set to ${hub.name}',
                              style: GoogleFonts.spaceGrotesk(color: AppTheme.brandPrimary, fontWeight: FontWeight.w700),
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.brandPrimary,
                        side: const BorderSide(color: AppTheme.brandPrimary),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.map_rounded, size: 14),
                      label: const Text('Show on Map'),
                      onPressed: () {
                        ref.read(userLocationProvider.notifier).setPresetLocation(hub);
                        ref.read(activeViewingHubProvider.notifier).state = hub;
                        Navigator.pop(ctx);
                        context.go('/radar');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandCyan,
                        foregroundColor: AppTheme.voidCanvas,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Text(
                'APPROACHING BMTC BUSES (${matchingUnits.length})',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.brandPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),

              Expanded(
                child: ListView.separated(
                  itemCount: matchingUnits.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final unit = matchingUnits[idx];
                    final bool isCrush = unit.occupancyStatus == 'CRUSH';
                    final Color occColor = isCrush
                        ? AppTheme.statusCrush
                        : (unit.occupancyStatus == 'HIGH' || unit.occupancyStatus == 'MODERATE'
                            ? AppTheme.statusModerate
                            : AppTheme.statusAvailable);

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceDim,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderContrast),
                      ),
                      child: Column(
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
                                      color: unit.primaryColor.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: unit.primaryColor, width: 1.2),
                                    ),
                                    child: Text(
                                      unit.unitCode,
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: unit.primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    unit.operatorLabel,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.timer_rounded, size: 14, color: AppTheme.brandPrimary),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${unit.etaMinutes} min away',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.brandPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            unit.corridorTitle,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Dual Intelligence Badge
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: occColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: occColor.withValues(alpha: 0.4)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Live camera',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: occColor,
                                        ),
                                      ),
                                      Text(
                                        unit.hasLiveDetection
                                            ? '${unit.yoloHeadcount}/${unit.yoloCapacity} on board (${unit.yoloOccupancyStatus.toLowerCase()})'
                                            : 'No camera yet',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: unit.hasLiveDetection ? AppTheme.textPrimary : AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppTheme.brandPrimary.withValues(alpha: 0.25)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Expected crowd',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.brandPrimary,
                                        ),
                                      ),
                                      Text(
                                        unit.hasLivePrediction
                                            ? '${unit.aiPredictedOccupancy.toStringAsFixed(0)}% (${unit.aiPredictedSurgeStatus.toLowerCase()})'
                                            : 'Unavailable',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: unit.hasLivePrediction ? AppTheme.textPrimary : AppTheme.textMuted,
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
                    );
                  },
                ),
              ),
            ],
          ),
        );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    ref.watch(allBengaluruStopsProvider);
    final userLoc = ref.watch(userLocationProvider);
    final allStops = BengaluruStopsRegistry.allStops;

    // Fast indexed search across all 10,127 official Bengaluru BMTC bus stops
    final filteredStops = BengaluruStopsRegistry.searchStops(
      _searchQuery,
      zone: _selectedZone,
      limit: 200,
    );

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        backgroundColor: AppTheme.voidCanvas,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isKannada ? 'ಬೆಂಗಳೂರು ಬಸ್ ನಿಲ್ದಾಣಗಳು' : 'Bengaluru bus stops',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              isKannada
                  ? '${allStops.length} ನಿಲ್ದಾಣಗಳು · ಲೈವ್ ಬಸ್ಸುಗಳು ಮತ್ತು ಜನಸಂದಣಿ ಮುನ್ಸೂಚನೆ'
                  : '${allStops.length} stops · live buses & crowd forecast',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              style: GoogleFonts.dmSans(color: AppTheme.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: isKannada
                    ? '118 ನಿಲ್ದಾಣಗಳನ್ನು ಹುಡುಕಿ (ಉದಾ: ಇಂದಿರಾನಗರ, ಜಯನಗರ, ವೈಟ್‌ಫೀಲ್ಡ್, ಹೆಬ್ಬಾಳ)...'
                    : 'Search 118 stops (e.g. Indiranagar, Jayanagar, Whitefield, Hebbal)...',
                hintStyle: GoogleFonts.dmSans(color: AppTheme.textMuted, fontSize: 11.5),
                prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.brandPrimary, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.textSecondary),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppTheme.surfaceCard,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.borderContrast),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.brandPrimary, width: 1.5),
                ),
              ),
            ),
          ),

          // Zone Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _zones.map((zone) {
                final isSelected = _selectedZone == zone;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(zone),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedZone = zone),
                    backgroundColor: AppTheme.surfaceCard,
                    selectedColor: AppTheme.brandPrimary.withValues(alpha: 0.25),
                    labelStyle: GoogleFonts.spaceGrotesk(
                      fontSize: 10,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // Results Counter
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isKannada
                      ? '${allStops.length} ರಲ್ಲಿ ${filteredStops.length} ನಿಲ್ದಾಣಗಳು'
                      : 'SHOWING ${filteredStops.length} OF ${allStops.length} STOPS',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  isKannada ? 'ಲೈವ್ ಬಸ್ ವೀಕ್ಷಿಸಲು ಟ್ಯಾಪ್ ಮಾಡಿ' : 'TAP STOP TO VIEW LIVE BUSES',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandCyan,
                  ),
                ),
              ],
            ),
          ),

          // Stops List View
          Expanded(
            child: filteredStops.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.location_off_rounded, size: 40, color: AppTheme.textMuted),
                        const SizedBox(height: 10),
                        Text(
                          'No bus stops matched "$_searchQuery"',
                          style: GoogleFonts.spaceGrotesk(color: AppTheme.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: filteredStops.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final stop = filteredStops[idx];
                      final dist = LocationService.calculateDistanceMeters(
                        startLatitude: userLoc.latitude,
                        startLongitude: userLoc.longitude,
                        endLatitude: stop.latitude,
                        endLongitude: stop.longitude,
                      );
                      final walkMins = LocationService.estimateWalkingMinutes(dist);
                      final isCurrentLoc = (userLoc.latitude - stop.latitude).abs() < 0.001 &&
                          (userLoc.longitude - stop.longitude).abs() < 0.001;

                      return InkWell(
                        onTap: () => _showStopBusesModal(context, stop),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isCurrentLoc ? AppTheme.brandPrimary.withValues(alpha: 0.08) : AppTheme.surfaceCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCurrentLoc ? AppTheme.brandPrimary : AppTheme.borderContrast,
                              width: isCurrentLoc ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isCurrentLoc ? AppTheme.brandPrimary : AppTheme.surfaceDim,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isCurrentLoc ? AppTheme.brandPrimary : AppTheme.borderContrast,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.directions_bus_rounded,
                                      color: isCurrentLoc ? AppTheme.voidCanvas : AppTheme.brandPrimary,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          stop.name,
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          stop.landmark,
                                          style: GoogleFonts.dmSans(
                                            fontSize: 10.5,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.brandCyan.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          stop.zone.toUpperCase(),
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.brandCyan,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        dist < 1000 ? '${dist.round()}m' : '${(dist / 1000).toStringAsFixed(1)}km',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.brandPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Connecting Routes Badges
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: stop.connectedRoutes.take(5).map((route) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceDim,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: AppTheme.borderContrast),
                                    ),
                                    child: Text(
                                      route,
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),

                              // Card Footer: Quick Actions
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${stop.platforms.length} Platforms • $walkMins min walk',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 10,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Text(
                                        'View Buses',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.brandPrimary,
                                        ),
                                      ),
                                      const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppTheme.brandPrimary),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
