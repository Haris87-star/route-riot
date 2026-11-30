import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../models/bus_status_model.dart';
import '../providers/transit_provider.dart';
import '../services/location_service.dart';
import '../widgets/crowd_alarm_modal.dart';
import '../widgets/carbon_offset_widget.dart';
import '../widgets/route_trajectory_modal.dart';
import '../widgets/live_detection_status_card.dart';
import '../widgets/stop_buses_sheet.dart';
import 'bus_stops_directory_screen.dart';

/// Screen 1: Home Dashboard & Nearby Transit Hub
/// Implements high-accuracy commuter GPS geolocation,
/// nearby & upcoming buses for commuter's real-time position,
/// Google Maps multi-modal transit preview (BMTC, KSRTC, Metro, Train),
/// smart crowd density bypass card, and direct seat reservation modal.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isAcquiringGps = false;
  bool _autoFollowLiveLocation = true;
  Timer? _liveLocationTimer;
  Timer? _liveTelemetryTimer;

  @override
  void initState() {
    super.initState();
    // Automatically lock onto commuter's live GPS on Home open so the bus list
    // immediately reflects real official BMTC buses at their nearest Bengaluru stop.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await BengaluruStopsRegistry.ensureLoaded();
      if (!mounted) return;
      await ref.read(userLocationProvider.notifier).refreshGpsLocation();
    });
    _liveLocationTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _autoFollowLiveLocation && !_isAcquiringGps) {
        ref.read(userLocationProvider.notifier).refreshGpsLocation();
      }
    });
    // Auto-poll live telemetry every 600ms so real camera detections and predictions from other phones appear immediately
    _liveTelemetryTimer = Timer.periodic(const Duration(milliseconds: 600), (_) {
      if (mounted) {
        final loc = ref.read(userLocationProvider);
        final nearest = LocationService.findNearestBmtcStop(loc.latitude, loc.longitude).stop;
        ref.invalidate(stopLiveTelemetryProvider(nearest));
        ref.invalidate(latestLiveDetectionProvider);
      }
    });
  }

  @override
  void dispose() {
    _liveLocationTimer?.cancel();
    _liveTelemetryTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleAcquireLocation() async {
    setState(() {
      _isAcquiringGps = true;
      _autoFollowLiveLocation = true;
    });

    await ref.read(userLocationProvider.notifier).refreshGpsLocation();
    if (!mounted) return;
    final loc = ref.read(userLocationProvider);
    final nearest = LocationService.findNearestBmtcStop(loc.latitude, loc.longitude).stop;
    ref.invalidate(stopLiveTelemetryProvider(nearest));

    setState(() {
      _isAcquiringGps = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.surfaceCard,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.gps_fixed_rounded,
                  color: AppTheme.brandCyan, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${loc.sourceBadge}: ${nearest.name} (±${loc.accuracyMeters.toStringAsFixed(0)}m)',
                  style: GoogleFonts.spaceGrotesk(
                      color: AppTheme.brandCyan, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  void _showStationSelectorModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final userLoc = ref.read(userLocationProvider);
            final filteredStops = LocationService.searchStops(query);

            return Container(
              height: MediaQuery.of(context).size.height * 0.78,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                    top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.borderContrast,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Choose a Bengaluru bus stop (${BengaluruStopsRegistry.totalCount})',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded,
                            size: 18, color: AppTheme.textSecondary),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Directory Link Button
                  InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const BusStopsDirectoryScreen()),
                      );
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color:
                                AppTheme.brandPrimary.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.format_list_bulleted_rounded,
                              size: 15, color: AppTheme.brandPrimary),
                          const SizedBox(width: 8),
                          Text(
                            'Open All ${BengaluruStopsRegistry.totalCount} Bengaluru Bus Stops Directory',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    onChanged: (val) => setModalState(() => query = val),
                    style: GoogleFonts.spaceGrotesk(
                        color: AppTheme.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      hintText:
                          'Search 118 Bengaluru stops & stations (e.g. Hebbal, Jayanagar)...',
                      hintStyle: GoogleFonts.spaceGrotesk(
                          color: AppTheme.textMuted, fontSize: 12),
                      prefixIcon: const Icon(Icons.search_rounded,
                          size: 18, color: AppTheme.brandPrimary),
                      filled: true,
                      fillColor: AppTheme.voidCanvas,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppTheme.borderContrast),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filteredStops.length,
                      separatorBuilder: (_, __) => const Divider(
                          color: AppTheme.borderSubtle, height: 1),
                      itemBuilder: (context, idx) {
                        final stop = filteredStops[idx];
                        final distMeters =
                            LocationService.calculateDistanceMeters(
                          startLatitude: userLoc.latitude,
                          startLongitude: userLoc.longitude,
                          endLatitude: stop.latitude,
                          endLongitude: stop.longitude,
                        );
                        final isCurrent =
                            (userLoc.latitude - stop.latitude).abs() < 0.0005 &&
                                (userLoc.longitude - stop.longitude).abs() <
                                    0.0005;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: (isCurrent
                                      ? AppTheme.brandPrimary
                                      : AppTheme.surfaceDim)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isCurrent
                                    ? AppTheme.brandPrimary
                                    : AppTheme.borderContrast,
                              ),
                            ),
                            child: Icon(
                              isCurrent
                                  ? Icons.my_location_rounded
                                  : Icons.directions_bus_rounded,
                              size: 16,
                              color: isCurrent
                                  ? AppTheme.brandPrimary
                                  : AppTheme.brandCyan,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  stop.name,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 13,
                                    fontWeight: isCurrent
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isCurrent
                                        ? AppTheme.brandPrimary
                                        : AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.voidCanvas,
                                  borderRadius: BorderRadius.circular(4),
                                  border:
                                      Border.all(color: AppTheme.borderSubtle),
                                ),
                                child: Text(
                                  stop.zone,
                                  style: GoogleFonts.spaceGrotesk(
                                      fontSize: 9.5, color: AppTheme.textMuted),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            '${stop.landmark} • ${(distMeters / 1000).toStringAsFixed(1)} km away (${LocationService.estimateWalkingMinutes(distMeters)} min walk)',
                            style: GoogleFonts.dmSans(
                                fontSize: 11, color: AppTheme.textSecondary),
                          ),
                          onTap: () {
                            setState(() => _autoFollowLiveLocation = false);
                            ref
                                .read(userLocationProvider.notifier)
                                .setPresetLocation(stop);
                            Navigator.pop(ctx);
                          },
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

  void _showSeatReservationSheet(BuildContext context, BusStatusModel bus) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        String selectedBerth = '14A';
        String selectedDeck = 'Lower Deck';

        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                    top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                                  color: AppTheme.brandPrimary
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: AppTheme.brandPrimary
                                          .withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  bus.routeCode ?? '356-C',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.brandPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'RESERVE SEAT',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            bus.modelName,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color:
                              AppTheme.statusAvailable.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppTheme.statusAvailable
                                  .withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          '${bus.capacity - bus.passengerCount} SEATS OPEN',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.statusAvailable,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Select Reserved Berth (90-Second Lock):',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _buildBerthChip(
                          '14A', 'Window (Lower Deck)', selectedBerth == '14A',
                          () {
                        setModalState(() {
                          selectedBerth = '14A';
                          selectedDeck = 'Lower Deck';
                        });
                      }),
                      const SizedBox(width: 8),
                      _buildBerthChip(
                          '12B', 'Aisle (Lower Deck)', selectedBerth == '12B',
                          () {
                        setModalState(() {
                          selectedBerth = '12B';
                          selectedDeck = 'Lower Deck';
                        });
                      }),
                      const SizedBox(width: 8),
                      _buildBerthChip(
                          '18F', 'Front Panoramic', selectedBerth == '18F', () {
                        setModalState(() {
                          selectedBerth = '18F';
                          selectedDeck = 'Upper Deck';
                        });
                      }),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDim,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined,
                            size: 18, color: AppTheme.brandPrimary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Hold duration: 90 seconds. Seat holds free of charge with BMTC Namma Pass balance.',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: Text('Confirm Berth $selectedBerth'),
                          onPressed: () {
                            ref
                                .read(seatReservationProvider.notifier)
                                .selectSeat(
                                  selectedBerth,
                                  deck: selectedDeck,
                                );
                            ref
                                .read(seatReservationProvider.notifier)
                                .confirmReservation();
                            Navigator.pop(ctx);
                            context.push('/passes');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.brandPrimary,
                            foregroundColor: AppTheme.textInverse,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBerthChip(
      String berth, String description, bool isSelected, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.brandPrimary.withValues(alpha: 0.18)
                : AppTheme.surfaceDim,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
              width: 1.4,
            ),
          ),
          child: Column(
            children: [
              Text(
                berth,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color:
                      isSelected ? AppTheme.brandPrimary : AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  fontSize: 9.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(allBengaluruStopsProvider);
    final isKannada = ref.watch(kannadaModeProvider);
    final activeFilter = ref.watch(quickFilterProvider);
    final userLoc = ref.watch(userLocationProvider);
    final nearbyBuses = ref.watch(nearbyUpcomingBusesProvider);
    final multiModalUnits = ref.watch(multiModalTransitFleetProvider);

    // Resolve the closest official BMTC bus stop to the commuter's live GPS location
    final nearestStopMatch =
        LocationService.findNearestBmtcStop(userLoc.latitude, userLoc.longitude);
    final GeoPoint nearestStop = nearestStopMatch.stop;
    final nearestStopTelemetryAsync =
        ref.watch(stopLiveTelemetryProvider(nearestStop));
    final List<Map<String, dynamic>> rawNearestBuses =
        ((nearestStopTelemetryAsync.valueOrNull?['buses'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

    // Phone 1 Requirement: Display ONLY synced values (buses with real live camera detection sync)
    final List<Map<String, dynamic>> filteredLiveLocationBuses = rawNearestBuses.where((bus) {
      final bool isSynced = bus['is_synced'] == true;
      final liveDet = bus['live_detection'] is Map ? bus['live_detection'] as Map : null;
      final bool hasLiveCam = liveDet != null &&
          (liveDet['has_live_camera'] == true || liveDet['has_live_detection'] == true);
      // Strictly require live camera sync — do NOT allow unsynced simulated GPS buses to show
      if (!hasLiveCam && !isSynced) return false;

      final code = (bus['route_code'] ?? '').toString();
      final origin = (bus['origin'] ?? '').toString();
      final dest = (bus['destination'] ?? '').toString();
      final service = (bus['service_type'] ?? '').toString();
      final stopsList =
          ((bus['stops'] as List?) ?? const []).map((s) => s.toString());

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matches = code.toLowerCase().contains(q) ||
            origin.toLowerCase().contains(q) ||
            dest.toLowerCase().contains(q) ||
            service.toLowerCase().contains(q) ||
            stopsList.any((s) => s.toLowerCase().contains(q));
        if (!matches) return false;
      }

      switch (activeFilter) {
        case 'BETL_EXPRESS':
          return code.toUpperCase().contains('356') ||
              service.toLowerCase().contains('express') ||
              service.toLowerCase().contains('vajra');
        case 'VAJRA_AC':
          return service.toLowerCase().contains('ac') ||
              service.toLowerCase().contains('vajra') ||
              service.toLowerCase().contains('volvo');
        case 'LOW_CROWD':
          final det = bus['live_detection'] is Map
              ? bus['live_detection'] as Map
              : null;
          final pred = bus['crowd_prediction'] is Map
              ? bus['crowd_prediction'] as Map
              : null;
          final pct = ((det?['occupancy_percentage'] ??
                  pred?['predicted_occupancy_percentage']) as num?)
              ?.toDouble();
          return pct == null || pct < 60.0;
        case 'NEARBY_ONLY':
          return nearestStopMatch.distanceMeters < 1500.0;
        default:
          return true;
      }
    }).toList();

    // Prepend or update active live camera units (such as Test Bus RR_BUS_01) from multiModalUnits
    for (final unit in multiModalUnits) {
      if (unit.hasLiveDetection) {
        final mapData = {
          'bus_id': unit.id,
          'route_id': unit.id,
          'route_code': unit.unitCode,
          'is_synced': true,
          'direction': 'LIVE CAMERA FEED',
          'full_name': 'Live Detected Bus (${unit.id})',
          'origin': unit.corridorTitle,
          'destination': 'Bengaluru Route',
          'service_type': 'LIVE CAMERA DETECTION',
          'trip_count': 99,
          'first_bus': '00:00',
          'last_bus': '23:59',
          'next_departures': ['LIVE NOW'],
          'next_bus_in_mins': 0,
          'stop_count': 1,
          'stop_index': 0,
          'stops': [unit.corridorTitle],
          'live_tracking': {'is_live_gps': true, 'bus_id': unit.id},
          'live_detection': {
            'has_live_camera': true,
            'has_live_detection': true,
            'is_synced': true,
            'camera_source': unit.modelName.isNotEmpty ? unit.modelName : 'Phone Hardware Camera (Rear)',
            'bus_id': unit.id,
            'passenger_count': unit.passengerCount,
            'capacity': unit.capacity,
            'occupancy_percentage': unit.occupancyPercentage,
            'occupancy_status': unit.occupancyStatus,
            'model_name': unit.yoloModelLabel,
            'inference_ms': unit.inferenceMs ?? 0.0,
          },
          'crowd_prediction': {
            'route_code': unit.unitCode,
            'availability': true,
            'predicted_occupancy_percentage': unit.aiPredictedOccupancy,
            'predicted_status': unit.aiPredictedSurgeStatus,
            'confidence': 0.95,
            'model_version': unit.aiModelLabel,
            'recommendation': unit.detourRecommendation ?? 'Live Camera Counting',
            'has_live_bus_camera': true,
          },
        };
        final existingIndex = filteredLiveLocationBuses.indexWhere((b) =>
            b['bus_id'] == unit.id ||
            b['route_id'] == unit.id ||
            b['route_code'] == unit.unitCode);
        if (existingIndex >= 0) {
          filteredLiveLocationBuses[existingIndex] = mapData;
        } else {
          filteredLiveLocationBuses.insert(0, mapData);
        }
      }
    }

    // Prepend or update active live camera stream from Phone 2 / Admin App (latestLiveDetectionProvider)
    final latestLive = ref.watch(latestLiveDetectionProvider).valueOrNull;
    if (latestLive != null && latestLive['has_live_detection'] == true) {
      final liveBusId = (latestLive['bus_id'] ?? 'RR_BUS_01').toString();
      final liveRouteCode = (latestLive['route_id'] ?? '356C').toString();
      final pred = latestLive['prediction'] is Map ? latestLive['prediction'] as Map : null;
      final liveCam = latestLive['camera_source'] ?? latestLive['source'] ?? 'Phone Hardware Camera (Rear)';
      final mapData = {
        'bus_id': liveBusId,
        'route_id': 'LIVE_$liveBusId',
        'route_code': liveRouteCode,
        'is_synced': true,
        'direction': 'LIVE CAMERA FEED',
        'full_name': 'Live Synced Bus ($liveBusId)',
        'origin': latestLive['stop_name'] ?? nearestStop.name,
        'destination': 'BMTC Route $liveRouteCode',
        'service_type': 'LIVE CAMERA DETECTION',
        'trip_count': 99,
        'first_bus': '00:00',
        'last_bus': '23:59',
        'next_departures': ['LIVE NOW'],
        'next_bus_in_mins': 0,
        'stop_count': 1,
        'stop_index': 0,
        'stops': [nearestStop.name],
        'live_tracking': {'is_live_gps': true, 'bus_id': liveBusId},
        'live_detection': {
          'has_live_camera': true,
          'has_live_detection': true,
          'is_synced': true,
          'camera_source': liveCam,
          'bus_id': liveBusId,
          'passenger_count': latestLive['passenger_count'] ?? 0,
          'capacity': latestLive['capacity'] ?? 55,
          'occupancy_percentage': latestLive['occupancy_percentage'] ?? 0.0,
          'occupancy_status': latestLive['occupancy_status'] ?? 'LOW',
          'model_name': latestLive['model_name'] ?? 'yolo26n.pt',
          'inference_ms': latestLive['inference_ms'] ?? 18.0,
        },
        'crowd_prediction': {
          'route_code': liveRouteCode,
          'availability': true,
          'predicted_occupancy_percentage': pred?['predicted_occupancy_percentage'] ?? latestLive['occupancy_percentage'],
          'predicted_status': pred?['predicted_status'] ?? latestLive['occupancy_status'],
          'confidence': pred?['confidence'] ?? 0.91,
          'model_version': pred?['model_version'] ?? 'RouteRiot-BMTC-XGBOOST-v1.1',
          'recommendation': pred?['recommendation'] ?? 'Live camera stream synced',
          'has_live_bus_camera': true,
        },
      };

      final existingIndex = filteredLiveLocationBuses.indexWhere((b) =>
          b['bus_id'] == liveBusId ||
          b['route_id'] == liveBusId ||
          (b['live_detection'] is Map && b['live_detection']['bus_id'] == liveBusId));
      if (existingIndex >= 0) {
        filteredLiveLocationBuses[existingIndex] = mapData;
      } else {
        filteredLiveLocationBuses.insert(0, mapData);
      }
    }

    // Apply quick filter & search query across real nearby buses — strictly live camera synced only
    List<NearbyBusSummary> displayedNearbyBuses = nearbyBuses.where((summary) {
      final b = summary.bus;
      if (!b.hasLiveDetection) return false;
      // Do not duplicate if already in filteredLiveLocationBuses
      final already = filteredLiveLocationBuses.any((fb) =>
          fb['bus_id'] == b.busId ||
          fb['route_id'] == b.busId ||
          fb['route_code'] == b.routeCode);
      if (already) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchCode = b.routeCode?.toLowerCase().contains(q) ?? false;
        final matchName = b.routeName?.toLowerCase().contains(q) ?? false;
        final matchStop = b.nextStopName?.toLowerCase().contains(q) ?? false;
        if (!matchCode && !matchName && !matchStop) return false;
      }
      switch (activeFilter) {
        case 'BETL_EXPRESS':
          return b.routeCode == '356-C';
        case 'VAJRA_AC':
          return b.modelName.contains('Volvo');
        case 'LOW_CROWD':
          return b.occupancyPercentage < 50.0;
        case 'NEARBY_ONLY':
          return summary.distanceMeters < 1000.0;
        default:
          return true;
      }
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      body: RefreshIndicator(
        color: AppTheme.brandPrimary,
        backgroundColor: AppTheme.surfaceCard,
        onRefresh: () async {
          ref.invalidate(backendHealthProvider);
          ref.invalidate(fleetStatusProvider);
          await ref.read(userLocationProvider.notifier).refreshGpsLocation();
          final updatedLoc = ref.read(userLocationProvider);
          final refreshedStop = LocationService.findNearestBmtcStop(
            updatedLoc.latitude,
            updatedLoc.longitude,
          ).stop;
          ref.invalidate(stopLiveTelemetryProvider(refreshedStop));
          await Future.delayed(const Duration(milliseconds: 400));
        },
        child: CustomScrollView(
          slivers: [
            // ==========================================
            // Sliver Header: Real Commuter Geolocation
            // ==========================================
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CrowdAlarmActiveBanner(),
                    const LiveDetectionStatusCard(),
                    // Commuter Live Location Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderContrast),
                        boxShadow: AppTheme.cardShadow,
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
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: userLoc.isGpsActive
                                          ? AppTheme.statusAvailable
                                          : AppTheme.brandPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    userLoc.sourceBadge,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: userLoc.isGpsActive
                                          ? AppTheme.statusAvailable
                                          : AppTheme.brandCyan,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                              // Locate Me GPS Refresh Button
                              InkWell(
                                onTap: _isAcquiringGps
                                    ? null
                                    : _handleAcquireLocation,
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: AppTheme.brandPrimary
                                            .withValues(alpha: 0.4)),
                                  ),
                                  child: Row(
                                    children: [
                                      _isAcquiringGps
                                          ? const SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AppTheme.brandPrimary),
                                            )
                                          : const Icon(
                                              Icons.my_location_rounded,
                                              size: 13,
                                              color: AppTheme.brandPrimary),
                                      const SizedBox(width: 5),
                                      Text(
                                        _isAcquiringGps
                                            ? 'Locating...'
                                            : 'Locate Me',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 10.5,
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
                          const SizedBox(height: 8),

                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                color: AppTheme.brandPrimary,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  userLoc.nearestLandmark,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.only(left: 24),
                            child: Text(
                              'Nearest boarding bay: ${userLoc.nearestStopName} • ${userLoc.distanceToNearestStopMeters.round()}m (${userLoc.walkingMinutesToNearestStop} min walk)',
                              style: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                color: AppTheme.brandCyan,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Direct Link to 118 Bus Stops Directory
                          Padding(
                            padding: const EdgeInsets.only(left: 24),
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const BusStopsDirectoryScreen()),
                              ),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.brandPrimary
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: AppTheme.brandPrimary
                                          .withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                        Icons.format_list_bulleted_rounded,
                                        size: 13,
                                        color: AppTheme.brandPrimary),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Browse All ${BengaluruStopsRegistry.totalCount} Bengaluru Bus Stops',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.brandPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.arrow_forward_ios_rounded,
                                        size: 9,
                                        color: AppTheme.brandPrimary),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Quick Station Preset Chips
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: InkWell(
                                    onTap: () =>
                                        _showStationSelectorModal(context),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brandCyan
                                            .withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                            color: AppTheme.brandCyan
                                                .withValues(alpha: 0.5)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.hub_rounded,
                                              size: 12,
                                              color: AppTheme.brandCyan),
                                          const SizedBox(width: 4),
                                          Text(
                                            'All ${BengaluruStopsRegistry.totalCount} Stops',
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.brandCyan,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                ...LocationService.presetStops.map((preset) {
                                  final isCurrent =
                                      (userLoc.latitude - preset.latitude)
                                                  .abs() <
                                              0.001 &&
                                          (userLoc.longitude - preset.longitude)
                                                  .abs() <
                                              0.001;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: InkWell(
                                      onTap: () {
                                        setState(() => _autoFollowLiveLocation = false);
                                        ref
                                            .read(userLocationProvider.notifier)
                                            .setPresetLocation(preset);
                                      },
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: isCurrent
                                              ? AppTheme.brandPrimary
                                                  .withValues(alpha: 0.2)
                                              : AppTheme.surfaceDim,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: isCurrent
                                                ? AppTheme.brandPrimary
                                                : AppTheme.borderContrast,
                                          ),
                                        ),
                                        child: Text(
                                          preset.name,
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 10.5,
                                            fontWeight: isCurrent
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: isCurrent
                                                ? AppTheme.brandPrimary
                                                : AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ==========================================
                    // GOOGLE TRANSIT MAP MULTI-MODAL PREVIEW
                    // ==========================================
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: AppTheme.brandCyan.withValues(alpha: 0.5),
                            width: 1.2),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.map_rounded,
                                      size: 17,
                                      color: AppTheme.brandCyan,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'GOOGLE TRANSIT LIVE MAP',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.brandCyan,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: AppTheme.brandPrimary
                                            .withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    'BMTC • KSRTC • METRO • TRAIN',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.brandPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Visual Multi-Modal Corridor Map Preview Strip
                          InkWell(
                            onTap: () {
                              context.push('/radar');
                            },
                            child: Container(
                              height: 130,
                              width: double.infinity,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.voidCanvas,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: AppTheme.borderSubtle),
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      if (displayedNearbyBuses.isNotEmpty)
                                        _buildMultiModalModePill(
                                            Icons.directions_bus_rounded,
                                            'BMTC ${displayedNearbyBuses.first.bus.routeCode ?? "City"}',
                                            AppTheme.brandPrimary,
                                            '${displayedNearbyBuses.first.etaMinutes}m ETA')
                                      else
                                        _buildMultiModalModePill(
                                            Icons.directions_bus_rounded,
                                            'BMTC City',
                                            AppTheme.brandPrimary,
                                            '3m ETA'),
                                      _buildMultiModalModePill(
                                          Icons.airport_shuttle_rounded,
                                          'KSRTC Airavat',
                                          const Color(0xFFE11D48),
                                          '14m ETA'),
                                      _buildMultiModalModePill(
                                          Icons.subway_rounded,
                                          'Metro Namma',
                                          AppTheme.statusAvailable,
                                          '3m ETA'),
                                      _buildMultiModalModePill(
                                          Icons.train_rounded,
                                          'SWR MEMU',
                                          AppTheme.brandSecondary,
                                          '7m ETA'),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceCard,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: AppTheme.brandCyan
                                              .withValues(alpha: 0.5)),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.fullscreen_rounded,
                                            size: 16,
                                            color: AppTheme.brandCyan),
                                        const SizedBox(width: 6),
                                        Text(
                                          'OPEN FULL GOOGLE MAPS WITH LIVE TRANSIT (${multiModalUnits.length} UNITS)',
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.brandCyan,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // DYNAMIC CROWD DENSITY BYPASS HERO CARD
                    Builder(
                      builder: (ctx) {
                        if (displayedNearbyBuses.isEmpty) {
                          return Container(
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceCard,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: AppTheme.brandPrimary, width: 1.4),
                              boxShadow: AppTheme.amberGlow,
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brandPrimary
                                            .withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.hub_rounded,
                                            size: 13,
                                            color: AppTheme.brandPrimary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            isKannada ? '118 ನಿಲ್ದಾಣಗಳ ಡೈರೆಕ್ಟರಿ' : '118 BUS STATIONS DIRECTORY',
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.brandPrimary,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brandCyan
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: AppTheme.brandCyan
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Text(
                                        'ALL ZONES',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.brandCyan,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isKannada
                                      ? 'ಬೆಂಗಳೂರಿನ ಎಲ್ಲಾ 118 ಬಸ್ ನಿಲ್ದಾಣಗಳನ್ನು ಅನ್ವೇಷಿಸಿ'
                                      : 'Explore All 118 Bengaluru Bus Stops & Stations',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isKannada
                                      ? 'ನಿಮ್ಮ ಸಮೀಪದ ಯಾವುದೇ ನಿಲ್ದಾಣವನ್ನು ಆರಿಸಿ ಲೈವ್ ಬಸ್ಸುಗಳು ಮತ್ತು ಆಸನ ಲಭ್ಯತೆಯನ್ನು ವೀಕ್ಷಿಸಿ'
                                      : 'Select any transit boarding bay across Central, South, East, North & West Bengaluru for live upcoming buses',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.format_list_bulleted_rounded, size: 16),
                                  label: Text(isKannada ? '${BengaluruStopsRegistry.totalCount} ನಿಲ್ದಾಣಗಳ ಡೈರೆಕ್ಟರಿ ತೆರೆಯಿರಿ' : 'Open All ${BengaluruStopsRegistry.totalCount} Bus Stops'),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const BusStopsDirectoryScreen()),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.brandPrimary,
                                    foregroundColor: AppTheme.textInverse,
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final topBus = displayedNearbyBuses.first.bus;
                        final altBus = displayedNearbyBuses.length > 1
                            ? displayedNearbyBuses[1].bus
                            : topBus;

                        final bool isTopCrowded = topBus.occupancyPercentage >= 70.0;
                        final bool hasAlternative = isTopCrowded && displayedNearbyBuses.length > 1;

                        final String badgeTitle = hasAlternative
                            ? (isKannada ? 'ಜನಸಂದಣಿ ಬೈಪಾಸ್ ಸಕ್ರಿಯ' : 'SMART REDIRECTION ACTIVE')
                            : (isKannada ? 'ಶಿಫಾರಸು ಮಾಡಿದ ಬಸ್ಸು' : 'OPTIMAL TRANSIT CHOICE');
                        final String badgePill = hasAlternative
                            ? (isKannada ? 'ಸಮಯ ಉಳಿಸಿ' : 'SAVE TIME')
                            : (isKannada ? 'ಆಸನ ಗ್ಯಾರಂಟಿ' : 'GUARANTEED SEATS');

                        final String heroHeading = hasAlternative
                            ? (isKannada
                                ? 'ಬಸ್ ${altBus.routeCode ?? "City"} ಗೆ ಬದಲಾಯಿಸಿ'
                                : 'Switch to Bus ${altBus.routeCode ?? "City"} (${altBus.modelName})')
                            : (isKannada
                                ? 'ಬಸ್ ${topBus.routeCode ?? "City"} ಆಯ್ಕೆಮಾಡಿ'
                                : 'Take Bus ${topBus.routeCode ?? "City"} (${topBus.modelName})');

                        final String heroSubheading = hasAlternative
                            ? (isKannada
                                ? '${userLoc.nearestStopName} ಕಡೆಗೆ • ದಟ್ಟಣೆಯ ${topBus.routeCode ?? "City"} ತಪ್ಪಿಸಿ'
                                : 'Approaching ${userLoc.nearestStopName} • Avoid crowded ${topBus.routeCode ?? "City"}')
                            : (isKannada
                                ? '${userLoc.nearestStopName} ಗೆ ಸಮೀಪದಲ್ಲಿದೆ • ಆರಾಮದಾಯಕ ಪ್ರಯಾಣ'
                                : 'Approaching ${userLoc.nearestStopName} • ${topBus.occupancyStatus} Crowd Load');

                        return Container(
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceCard,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: AppTheme.brandPrimary, width: 1.4),
                            boxShadow: AppTheme.amberGlow,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Badge & Title
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brandPrimary
                                            .withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.auto_awesome_rounded,
                                            size: 13,
                                            color: AppTheme.brandPrimary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            badgeTitle,
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.brandPrimary,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.statusAvailable
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: AppTheme.statusAvailable
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Text(
                                        badgePill,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.statusAvailable,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                Text(
                                  heroHeading,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  heroSubheading,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Head-to-Head Comparison Strip
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceDim,
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: AppTheme.borderSubtle),
                                  ),
                                  child: Row(
                                    children: [
                                      // First Column
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              hasAlternative
                                                  ? 'Bus ${topBus.routeCode ?? "City"}'
                                                  : 'Boarding Point',
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: hasAlternative ? AppTheme.statusCrush : AppTheme.brandCyan,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              hasAlternative
                                                  ? '${topBus.occupancyPercentage.toStringAsFixed(0)}% Load (${topBus.passengerCount}/${topBus.capacity} Pax)'
                                                  : userLoc.nearestStopName,
                                              style: GoogleFonts.dmSans(
                                                fontSize: 11,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                            Text(
                                              hasAlternative
                                                  ? '${topBus.speedKmH ?? 28} km/h • ${topBus.etaMinutes ?? 4}m ETA'
                                                  : '${userLoc.walkingMinutesToNearestStop} min walk to platform',
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: hasAlternative ? AppTheme.statusCrush : AppTheme.brandPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        width: 1,
                                        height: 40,
                                        color: AppTheme.borderContrast,
                                      ),
                                      // Second Column
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(left: 12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                hasAlternative
                                                    ? 'Bus ${altBus.routeCode ?? "City"} (Recommended)'
                                                    : 'Bus ${topBus.routeCode ?? "City"} (Approaching)',
                                                style: GoogleFonts.spaceGrotesk(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.statusAvailable,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                hasAlternative
                                                    ? '${altBus.occupancyPercentage.toStringAsFixed(0)}% Load (${altBus.capacity - altBus.passengerCount} Seats Open)'
                                                    : '${topBus.occupancyPercentage.toStringAsFixed(0)}% Load (${topBus.capacity - topBus.passengerCount} Seats Open)',
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 11,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                              Text(
                                                hasAlternative
                                                    ? '${altBus.speedKmH ?? 42} km/h • ${altBus.etaMinutes ?? 8}m ETA'
                                                    : '${topBus.speedKmH ?? 38} km/h • ${topBus.etaMinutes ?? 3}m ETA',
                                                style: GoogleFonts.spaceGrotesk(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.statusAvailable,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Hero Action CTA Buttons
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: ElevatedButton(
                                        onPressed: () {
                                          if (hasAlternative) {
                                            context.push('/redirection');
                                          } else {
                                            context.push('/radar');
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.brandPrimary,
                                          foregroundColor: AppTheme.textInverse,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                                hasAlternative
                                                    ? Icons.alt_route_rounded
                                                    : Icons.map_rounded,
                                                size: 18),
                                            const SizedBox(width: 6),
                                            Text(
                                              hasAlternative
                                                  ? (isKannada ? 'ಬೈಪಾಸ್ ಆಯ್ಕೆಮಾಡಿ' : 'Take Express Detour')
                                                  : (isKannada ? 'ನಕ್ಷೆಯಲ್ಲಿ ಟ್ರ್ಯಾಕ್ ಮಾಡಿ' : 'Track on Google Map'),
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: OutlinedButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) => const BusStopsDirectoryScreen()),
                                          );
                                        },
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                        ),
                                        child: Text(
                                          isKannada ? '${BengaluruStopsRegistry.totalCount} ನಿಲ್ದಾಣಗಳು' : '${BengaluruStopsRegistry.totalCount} Stops',
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    // Search & Quick Filter Bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderContrast),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded,
                              color: AppTheme.brandCyan, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              style: GoogleFonts.dmSans(
                                color: AppTheme.textPrimary,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: isKannada
                                    ? 'ಮಾರ್ಗ ಸಂಖ್ಯೆ ಅಥವಾ ನಿಲ್ದಾಣ ಹುಡುಕಿ...'
                                    : 'Search BMTC, KSRTC, Metro or Train station...',
                                hintStyle: GoogleFonts.dmSans(
                                  color: AppTheme.textMuted,
                                  fontSize: 13.5,
                                ),
                                border: InputBorder.none,
                              ),
                              onChanged: (val) {
                                setState(() {
                                  _searchQuery = val.trim();
                                });
                              },
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              color: AppTheme.textSecondary,
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick Filter Chips Rail
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(
                              'ALL',
                              isKannada ? 'ಎಲ್ಲಾ ಮಾರ್ಗಗಳು' : 'All Transit',
                              activeFilter),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                              'NEARBY_ONLY',
                              isKannada ? 'ಸಮೀಪದ (<1 ಕಿ.ಮೀ)' : 'Nearby (<1 km)',
                              activeFilter),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                              'BETL_EXPRESS',
                              isKannada
                                  ? 'ಬಿಇಟಿಎಲ್ ಎಕ್ಸ್‌ಪ್ರೆಸ್'
                                  : 'BETL Flyover',
                              activeFilter),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                              'VAJRA_AC',
                              isKannada ? 'ವಜ್ರ ಎಸಿ ಬಸ್ಸುಗಳು' : 'Vajra AC Only',
                              activeFilter),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                              'LOW_CROWD',
                              isKannada
                                  ? 'ಆಸನ ಲಭ್ಯತೆ (<50%)'
                                  : 'Guaranteed Seats',
                              activeFilter),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Section Heading: Live Official BMTC Buses Based on Commuter's Live Location
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.near_me_rounded,
                                  color: AppTheme.brandPrimary, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isKannada
                                          ? 'ನಿಮ್ಮ ಸ್ಥಳಕ್ಕೆ ಸಮೀಪದ ಬಸ್ಸುಗಳು'
                                          : 'Live buses near you',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${nearestStop.name} · ${nearestStopMatch.distanceMeters < 1000 ? '${nearestStopMatch.distanceMeters.round()}m' : '${(nearestStopMatch.distanceMeters / 1000).toStringAsFixed(1)} km'} (${nearestStopMatch.walkingMinutes}m walk)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => showStopBusesSheet(
                            context,
                            stop: nearestStop,
                            onTrackStarted: () => context.go('/radar'),
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppTheme.brandPrimary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${filteredLiveLocationBuses.length} synced buses',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            // ==========================================
            // Live Synced Official BMTC Bus List (Phone 1)
            // ==========================================
            if (nearestStopTelemetryAsync.isLoading &&
                filteredLiveLocationBuses.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppTheme.brandPrimary,
                    ),
                  ),
                ),
              )
            else if (filteredLiveLocationBuses.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return _buildLiveLocationBusCard(
                        filteredLiveLocationBuses[index],
                        nearestStop,
                      );
                    },
                    childCount: filteredLiveLocationBuses.length,
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Color(0xffe2e8f0)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xff132c3b).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.sync_rounded, color: Color(0xff132c3b), size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Awaiting Synced Bus Camera Feed',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xff132c3b),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Phone 1 displays ONLY live synced values',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        color: const Color(0xff475569),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Phone 1 is configured to display only real-time synced values from bus cameras. As soon as Phone 2 (or Admin App) starts predicting from its camera, the synced bus, its camera model, and live passenger counts will appear here automatically.',
                            style: GoogleFonts.dmSans(
                              fontSize: 13,
                              color: const Color(0xff1e293b),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Active live-camera buses feed (when any bus camera is streaming)
            if (displayedNearbyBuses.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final summary = displayedNearbyBuses[index];
                      final bus = summary.bus;
                      return _buildUpcomingBusCard(summary, bus, isKannada);
                    },
                    childCount: displayedNearbyBuses.length,
                  ),
                ),
              ),

            // ==========================================
            // Quick Civic Actions & Telemetry Ribbon
            // ==========================================
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  children: [
                    // Quick Civic Actions Grid
                    Row(
                      children: [
                        _buildActionTile(
                          icon: Icons.map_outlined,
                          title: 'Plan Route',
                          subtitle: 'Multi-Modal',
                          onTap: () => context.push('/routes'),
                        ),
                        const SizedBox(width: 10),
                        _buildActionTile(
                          icon: Icons.map_rounded,
                          title: 'Google Map',
                          subtitle: 'Multi-Modal',
                          onTap: () => context.push('/radar'),
                        ),
                        const SizedBox(width: 10),
                        _buildActionTile(
                          icon: Icons.qr_code_2_rounded,
                          title: 'Namma Pass',
                          subtitle: 'Wallet & QR',
                          onTap: () => context.push('/passes'),
                        ),
                        const SizedBox(width: 10),
                        _buildActionTile(
                          icon: Icons.alt_route_rounded,
                          title: 'Detour Bypass',
                          subtitle: 'Smart Divert',
                          onTap: () => context.push('/redirection'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Commute Telemetry Ribbon
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.insights_rounded,
                                size: 16,
                                color: AppTheme.brandPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isKannada
                                    ? 'ನಿಮ್ಮ ಸಾಪ್ತಾಹಿಕ ಪ್ರಯಾಣ ಉಳಿತಾಯ'
                                    : 'PERSONAL COMMUTE TELEMETRY (THIS WEEK)',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.brandPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildTelemetryStat('2.4 hrs',
                                  isKannada ? 'ಸಮಯ ಉಳಿತಾಯ' : 'Time Saved'),
                              _buildTelemetryDivider(),
                              _buildTelemetryStat(
                                  '84%',
                                  isKannada
                                      ? 'ಜನಸಂದಣಿ ತಪ್ಪಿಸಲಾಗಿದೆ'
                                      : 'Crush Bypassed'),
                              _buildTelemetryDivider(),
                              _buildTelemetryStat(
                                  '18',
                                  isKannada
                                      ? 'ಜಾಮ್ ತಪ್ಪಿಸಲಾಗಿದೆ'
                                      : 'Bottlenecks Avoided'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const CarbonOffsetCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiModalModePill(
      IconData icon, String label, Color color, String eta) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          Text(
            eta,
            style: GoogleFonts.jetBrainsMono(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveLocationBusCard(
      Map<String, dynamic> bus, GeoPoint boardingStop) {
    final routeCode = (bus['route_code'] ?? '').toString();
    final direction = (bus['direction'] ?? '').toString();
    final origin = (bus['origin'] ?? '').toString();
    final destination = (bus['destination'] ?? '').toString();
    final serviceType = (bus['service_type'] ?? 'BMTC Bus').toString();
    final firstBus = (bus['first_bus'] ?? '').toString();
    final lastBus = (bus['last_bus'] ?? '').toString();
    final stopCount = (bus['stop_count'] as num?)?.toInt() ?? 0;
    final nextDeps = ((bus['next_departures'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();

    final liveTrack =
        bus['live_tracking'] is Map ? bus['live_tracking'] as Map : null;
    final bool hasLiveGps = liveTrack?['is_live_gps'] == true;
    final liveDet =
        bus['live_detection'] is Map ? bus['live_detection'] as Map : null;
    final bool hasLiveCam = liveDet != null &&
        (liveDet['has_live_camera'] == true || liveDet['has_live_detection'] == true);
    final pred =
        bus['crowd_prediction'] is Map ? bus['crowd_prediction'] as Map : null;

    final String camSource = (liveDet != null && liveDet['camera_source'] != null)
        ? liveDet['camera_source'].toString()
        : (liveDet?['source']?.toString() ??
            (hasLiveCam
                ? 'Phone Hardware Camera (Rear)'
                : (hasLiveGps ? 'Bus GPS Telemetry' : 'Bus Hardware Camera')));

    final int pax = (liveDet?['passenger_count'] as num?)?.toInt() ?? 0;
    final int cap = (liveDet?['capacity'] as num?)?.toInt() ?? 50;
    final double occPct = (liveDet?['occupancy_percentage'] as num?)?.toDouble() ?? 0.0;
    final String occStatus = liveDet?['occupancy_status']?.toString() ?? 'LOW';
    final double inferenceMs = (liveDet?['inference_ms'] as num?)?.toDouble() ?? 0.0;
    final String modelName = liveDet?['model_name']?.toString() ?? 'yolo26n.pt';

    final double finalPredPct = (pred?['predicted_occupancy_percentage'] as num?)?.toDouble() ?? occPct;
    final String predStatus = pred?['predicted_status']?.toString() ?? occStatus;
    final double confidence = ((pred?['confidence'] as num?)?.toDouble() ?? 0.91) * 100;
    final String modelVer = pred?['model_version']?.toString() ?? 'RouteRiot-BMTC-XGBOOST-v1.1';
    final String recommendation = pred?['recommendation']?.toString() ?? 'Live camera stream synced';

    final Color statusColor = AppTheme.getCrowdColor(occStatus, percentage: occPct);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(
          color: Color(0xff132c3b),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header: Route Code + Destination + Sync Badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xff132c3b),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    routeCode,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        origin.isNotEmpty && destination.isNotEmpty
                            ? '$origin → $destination'
                            : (bus['full_name'] ?? routeCode).toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        nextDeps.isNotEmpty
                            ? '$serviceType · Next: ${nextDeps.take(2).join(', ')} · $stopCount stops'
                            : (firstBus.isNotEmpty
                                ? '$serviceType · $stopCount stops · $firstBus–$lastBus'
                                : '$serviceType · $stopCount stops'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xff059669).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xff059669),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'LIVE SYNCED',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xff059669),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 1. Camera Sensor Information
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xff132c3b).withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xff132c3b).withValues(alpha: 0.12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.videocam_rounded, size: 16, color: Color(0xff132c3b)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Camera Used: $camSource',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xff132c3b),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 2. Real Detected Values (YOLO26n + ByteTrack)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xffe2e8f0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'YOLO26n Detected Passengers',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xff475569),
                        ),
                      ),
                      Text(
                        '${inferenceMs > 0 ? '${inferenceMs.toStringAsFixed(1)} ms · ' : ''}$modelName',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xff475569),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$pax / $cap pax (${occPct.toStringAsFixed(1)}%)',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          occStatus.toUpperCase(),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (occPct / 100.0).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: const Color(0xffe2e8f0),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 3. Predicted Values (BMTC XGBoost ML)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xff132c3b).withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xff132c3b).withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '4-Hour XGBoost Forecast',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xff132c3b),
                        ),
                      ),
                      Text(
                        '${confidence.toStringAsFixed(0)}% conf',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xff132c3b),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${finalPredPct.toStringAsFixed(0)}% expected ($predStatus) · $modelVer · $recommendation',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xff1e293b),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      ref.read(liveTrackedRouteProvider.notifier).startTracking(
                            routeCode,
                            direction: direction.isNotEmpty ? direction : null,
                            boardingStop: boardingStop,
                          );
                      context.go('/radar');
                    },
                    icon: const Icon(Icons.my_location_rounded, size: 15),
                    label: Text(
                      'Track live',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff132c3b),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => showStopBusesSheet(
                    context,
                    stop: boardingStop,
                    onTrackStarted: () => context.go('/radar'),
                  ),
                  icon: const Icon(Icons.route_rounded,
                      size: 15, color: Color(0xff132c3b)),
                  label: Text(
                    'All stops',
                    style: GoogleFonts.dmSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xff132c3b),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xffcbd5e1)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingBusCard(
      NearbyBusSummary summary, BusStatusModel bus, bool isKannada) {
    Color crowdColor;
    if (bus.occupancyPercentage < 50.0) {
      crowdColor = AppTheme.statusAvailable;
    } else if (bus.occupancyPercentage < 80.0) {
      crowdColor = AppTheme.statusModerate;
    } else {
      crowdColor = AppTheme.statusCrush;
    }

    final bool isExpress = bus.routeCode == '356-C';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpress
              ? AppTheme.brandPrimary.withValues(alpha: 0.6)
              : AppTheme.borderContrast,
          width: isExpress ? 1.4 : 1.0,
        ),
        boxShadow: isExpress ? AppTheme.amberGlow : AppTheme.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Header: Route Code, Model & ETA Countdown
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isExpress
                            ? AppTheme.brandPrimary
                            : AppTheme.surfaceHigh,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        bus.routeCode ?? 'BMTC',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isExpress
                              ? AppTheme.textInverse
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bus.modelName,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          bus.licensePlate ?? 'KA-57-BMTC-001',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // ETA Countdown Pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.brandCyan.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: AppTheme.brandCyan.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 13, color: AppTheme.brandCyan),
                      const SizedBox(width: 4),
                      Text(
                        '${summary.etaMinutes}m ETA',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brandCyan,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Route Corridor Title
            Text(
              bus.routeName ?? 'Bengaluru Arterial Transit Corridor',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            // Proximity & Walk Time Strip
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDim,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.directions_walk_rounded,
                          size: 15, color: AppTheme.brandPrimary),
                      const SizedBox(width: 4),
                      Text(
                        '${summary.formattedDistance} from you',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        ' (${summary.walkingMinutesToStop}m walk)',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(Icons.speed_rounded,
                          size: 14, color: AppTheme.textMuted),
                      const SizedBox(width: 4),
                      Text(
                        '${bus.speedKmH ?? 42} km/h',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Live Crowd Density Progress Bar & Occupancy Label
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: crowdColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${bus.occupancyPercentage.toStringAsFixed(1)}% Load (${bus.passengerCount}/${bus.capacity} Pax)',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: crowdColor,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      bus.occupancyStatus,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: crowdColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (bus.occupancyPercentage / 100.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppTheme.surfaceDim,
                    valueColor: AlwaysStoppedAnimation<Color>(crowdColor),
                  ),
                ),
                const SizedBox(height: 8),

                // ==========================================
                // DUAL PREDICTION CROWD DISPLAY (YOLO26n + AI ML)
                // ==========================================
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.voidCanvas,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      // 1. YOLO26n + ByteTrack Live Stream Ingest
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.videocam_rounded, size: 11, color: AppTheme.brandPrimary),
                                const SizedBox(width: 3),
                                Text(
                                  'Live camera',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              bus.hasLiveDetection
                                  ? '${bus.passengerCount}/${bus.capacity} on board (${bus.occupancyPercentage.toStringAsFixed(0)}%)'
                                  : 'No camera yet',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: bus.hasLiveDetection ? crowdColor : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 28, color: AppTheme.borderSubtle),
                      const SizedBox(width: 10),
                      // 2. Real BMTC XGBoost ML Forecast
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.schedule_rounded, size: 12, color: AppTheme.brandPrimary),
                                const SizedBox(width: 4),
                                Text(
                                  'Expected crowd',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              bus.hasLivePrediction && bus.aiPredictedOccupancy != null
                                  ? '${bus.aiPredictedOccupancy!.toStringAsFixed(0)}% (${bus.aiPredictedSurgeStatus.toLowerCase()})'
                                  : 'Unavailable',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: bus.hasLivePrediction ? AppTheme.brandPrimary : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (summary.isDetourRecommended) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.statusCrush.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: AppTheme.statusCrush.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.alt_route_rounded,
                        size: 14, color: AppTheme.statusCrush),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        summary.detourReason,
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          color: AppTheme.statusCrush,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Functional Action Buttons
            Row(
              children: [
                // Reserve Seat Button
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.event_seat_rounded, size: 15),
                    label: Text(isKannada ? 'ಆಸನ ಕಾಯ್ದಿರಿಸಿ' : 'Reserve Seat'),
                    onPressed: () => _showSeatReservationSheet(context, bus),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandPrimary,
                      foregroundColor: AppTheme.textInverse,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Cabin View Button
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.airline_seat_recline_extra_rounded,
                        size: 15),
                    label: const Text('Cabin ToF'),
                    onPressed: () {
                      context.push('/cabin/${bus.busId}');
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Google Map Track Button
                IconButton(
                  icon: const Icon(Icons.map_rounded, size: 18),
                  color: AppTheme.brandCyan,
                  tooltip: 'Track on Google Map',
                  onPressed: () {
                    context.push('/radar');
                  },
                ),
                const SizedBox(width: 4),
                // Route Trajectory Stepper Button
                IconButton(
                  icon: const Icon(Icons.timeline_rounded, size: 18),
                  color: AppTheme.brandPrimary,
                  tooltip: 'Route Trajectory Stepper',
                  onPressed: () {
                    showRouteTrajectoryModal(
                      context,
                      busId: bus.busId,
                      onFocusMap: () => context.push('/radar'),
                    );
                  },
                ),
                const SizedBox(width: 4),
                // Set Crowd Alarm Button
                IconButton(
                  icon: const Icon(Icons.notifications_active_outlined, size: 18),
                  color: AppTheme.statusAvailable,
                  tooltip: 'Set Crowd Alarm',
                  onPressed: () {
                    showCrowdAlarmConfigModal(
                      context,
                      routeCode: bus.routeCode ?? '356-C',
                      stopName: bus.nextStopName ?? 'Bengaluru Concourse',
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderContrast),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: AppTheme.brandPrimary),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  fontSize: 9.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, String activeKey) {
    final isSelected = key == activeKey;
    return InkWell(
      onTap: () {
        ref.read(quickFilterProvider.notifier).state = key;
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.brandPrimary.withValues(alpha: 0.15)
              : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetryStat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppTheme.borderSubtle,
    );
  }
}
