import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';
import '../services/location_service.dart';
import 'crowd_alarm_modal.dart';

/// Handcrafted, human-friendly bottom sheet displayed whenever a user taps
/// ANY of Bengaluru's 10,127 bus stop icons on the map or directory.
/// Displays the original official BMTC bus list with complete route details
/// (origin, destination, service type, operating hours, real scheduled departures,
/// full stop sequence), live GPS tracking, live bus camera count, and BMTC XGBoost crowd forecast.
void showStopBusesSheet(
  BuildContext context, {
  required GeoPoint stop,
  VoidCallback? onTrackStarted,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _StopBusesSheetBody(
      stop: stop,
      onTrackStarted: onTrackStarted,
    ),
  );
}

class _StopBusesSheetBody extends ConsumerStatefulWidget {
  final GeoPoint stop;
  final VoidCallback? onTrackStarted;

  const _StopBusesSheetBody({
    required this.stop,
    this.onTrackStarted,
  });

  @override
  ConsumerState<_StopBusesSheetBody> createState() =>
      _StopBusesSheetBodyState();
}

class _StopBusesSheetBodyState extends ConsumerState<_StopBusesSheetBody> {
  String _filterQuery = '';
  final Set<String> _expandedBusKeys = {};

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final userLoc = ref.watch(userLocationProvider);
    final telemetryAsync = ref.watch(stopLiveTelemetryProvider(widget.stop));

    final double distM = LocationService.calculateDistanceMeters(
      startLatitude: userLoc.latitude,
      startLongitude: userLoc.longitude,
      endLatitude: widget.stop.latitude,
      endLongitude: widget.stop.longitude,
    );
    final String distLabel = distM < 1000
        ? (isKannada ? '${distM.round()} ಮೀಟರ್ ದೂರ' : '${distM.round()} m away')
        : (isKannada
            ? '${(distM / 1000).toStringAsFixed(1)} ಕಿ.ಮೀ ದೂರ'
            : '${(distM / 1000).toStringAsFixed(1)} km away');

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      decoration: const BoxDecoration(
        color: AppTheme.voidCanvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 12),
            decoration: BoxDecoration(
              color: AppTheme.borderContrast,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Clean Stop Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.stop.name,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${widget.stop.zone} Bengaluru · $distLabel',
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh live buses',
                  icon: const Icon(Icons.refresh_rounded,
                      size: 20, color: AppTheme.brandPrimary),
                  onPressed: () =>
                      ref.invalidate(stopLiveTelemetryProvider(widget.stop)),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded,
                      size: 20, color: AppTheme.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Inline quick bus filter
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: TextField(
              onChanged: (v) =>
                  setState(() => _filterQuery = v.trim().toLowerCase()),
              style:
                  GoogleFonts.dmSans(fontSize: 14, color: AppTheme.textPrimary),
              decoration: InputDecoration(
                hintText: isKannada
                    ? 'ಬಸ್ ಸಂಖ್ಯೆ ಅಥವಾ ಗಮ್ಯಸ್ಥಾನ ಹುಡುಕಿ...'
                    : 'Filter by bus number or destination',
                hintStyle: GoogleFonts.dmSans(
                    fontSize: 13.5, color: AppTheme.textMuted),
                prefixIcon: const Icon(Icons.search_rounded,
                    size: 19, color: AppTheme.textMuted),
                filled: true,
                fillColor: AppTheme.surfaceDim,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.borderSubtle),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.borderSubtle),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.brandPrimary),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppTheme.borderSubtle),

          // Original Complete BMTC Bus List
          Expanded(
            child: telemetryAsync.when(
              loading: () => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.brandPrimary),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Loading buses at ${widget.stop.name}...',
                      style: GoogleFonts.dmSans(
                          fontSize: 13.5, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load live bus list',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Make sure the Route Riot backend is running.',
                        style: GoogleFonts.dmSans(
                            fontSize: 13, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton(
                        onPressed: () => ref
                            .invalidate(stopLiveTelemetryProvider(widget.stop)),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (data) {
                final rawBuses = (data['buses'] as List?) ?? const [];
                final List<Map<String, dynamic>> buses =
                    rawBuses.whereType<Map<String, dynamic>>().where((b) {
                  if (_filterQuery.isEmpty) return true;
                  final code = (b['route_code'] ?? '').toString().toLowerCase();
                  final full = (b['full_name'] ?? '').toString().toLowerCase();
                  final stops = ((b['stops'] as List?) ?? const [])
                      .join(' ')
                      .toLowerCase();
                  return code.contains(_filterQuery) ||
                      full.contains(_filterQuery) ||
                      stops.contains(_filterQuery);
                }).toList();

                if (buses.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.directions_bus_outlined,
                              size: 36, color: AppTheme.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            rawBuses.isEmpty
                                ? 'No scheduled BMTC buses found for this stop'
                                : 'No buses match "$_filterQuery"',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (data['error'] != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              data['error'].toString(),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(
                                  fontSize: 12, color: AppTheme.statusCrush),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                      child: Text(
                        isKannada
                            ? 'ಈ ನಿಲ್ದಾಣದಿಂದ ${buses.length} BMTC ಬಸ್ಸುಗಳು'
                            : '${buses.length} BMTC bus${buses.length == 1 ? '' : 'es'} from this stop',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: buses.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          indent: 20,
                          endIndent: 20,
                          color: AppTheme.borderSubtle,
                        ),
                        itemBuilder: (context, idx) =>
                            _buildBusRow(context, buses[idx], isKannada),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusRow(
      BuildContext context, Map<String, dynamic> bus, bool isKannada) {
    final String routeCode = (bus['route_code'] ?? '').toString();
    final String direction = (bus['direction'] ?? 'UP').toString();
    final String fullName = (bus['full_name'] ?? '').toString();
    final String serviceType = (bus['service_type'] ?? 'BMTC').toString();
    final int stopCount = (bus['stop_count'] as num?)?.toInt() ?? 0;
    final int stopIndex = (bus['stop_index'] as num?)?.toInt() ?? -1;
    final String firstBus = (bus['first_bus'] ?? '').toString();
    final String lastBus = (bus['last_bus'] ?? '').toString();
    final List<String> nextDeps =
        ((bus['next_departures'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();
    final int? nextMins = (bus['next_bus_in_mins'] as num?)?.toInt();
    final List<String> stops =
        ((bus['stops'] as List?) ?? const []).map((e) => e.toString()).toList();

    final Map<String, dynamic> liveTracking =
        (bus['live_tracking'] as Map<String, dynamic>?) ?? const {};
    final bool hasLiveGps = liveTracking['is_live_gps'] == true;

    final Map<String, dynamic> liveDet =
        (bus['live_detection'] as Map<String, dynamic>?) ?? const {};
    final bool hasLiveCam = liveDet['has_live_camera'] == true;

    final Map<String, dynamic> crowdPred =
        (bus['crowd_prediction'] as Map<String, dynamic>?) ?? const {};
    final double? predPct =
        (crowdPred['predicted_occupancy_percentage'] as num?)?.toDouble();
    final String predStatus =
        (crowdPred['predicted_status'] ?? '').toString().toLowerCase();

    final String key = '${routeCode}_$direction';
    final bool isExpanded = _expandedBusKeys.contains(key);

    final String timingLabel = hasLiveGps
        ? 'Live GPS'
        : (nextMins != null
            ? (nextMins <= 60 ? 'in $nextMins min' : 'Next ${nextDeps.first}')
            : (firstBus.isNotEmpty ? firstBus : '--'));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Route badge + Real Origin → Destination + Live/Next Timing
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  routeCode,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textInverse,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isNotEmpty ? fullName : 'BMTC Route $routeCode',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$serviceType · $stopCount stops${firstBus.isNotEmpty && lastBus.isNotEmpty ? ' · $firstBus–$lastBus' : ''}',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                timingLabel,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: hasLiveGps
                      ? AppTheme.statusAvailable
                      : AppTheme.brandPrimary,
                ),
              ),
            ],
          ),

          // Row 2: Real Next Scheduled Departures & Live GPS speed if active
          if (nextDeps.isNotEmpty || hasLiveGps) ...[
            const SizedBox(height: 8),
            Text(
              hasLiveGps
                  ? 'Live at ${liveTracking['current_stop'] ?? 'en route'} · ${liveTracking['speed_kmh'] ?? 0} km/h'
                  : 'Scheduled departures: ${nextDeps.join(', ')}',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],

          // Row 3: Unique Route Riot Crowd Intelligence (Live Bus Camera + BMTC XGBoost Forecast)
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.videocam_outlined,
                    size: 14,
                    color:
                        hasLiveCam ? AppTheme.brandPrimary : AppTheme.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    hasLiveCam
                        ? 'Live: ${liveDet['passenger_count']}/${liveDet['capacity']} (${liveDet['occupancy_percentage']}%)'
                        : 'Live camera: waiting',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight:
                          hasLiveCam ? FontWeight.w600 : FontWeight.w400,
                      color: hasLiveCam
                          ? AppTheme.textPrimary
                          : AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
              if (predPct != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 14,
                      color: AppTheme.getCrowdColor(predStatus,
                          percentage: predPct),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Expected crowd: ${predPct.toStringAsFixed(0)}% ($predStatus)',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.getCrowdColor(predStatus,
                            percentage: predPct),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Row 4: Clean Human Actions (Track Live + Full Stop List + Crowd Alarm)
          const SizedBox(height: 10),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  ref.read(liveTrackedRouteProvider.notifier).startTracking(
                        routeCode,
                        direction: direction,
                        boardingStop: widget.stop,
                      );
                  Navigator.pop(context);
                  widget.onTrackStarted?.call();
                },
                icon: const Icon(Icons.my_location_rounded, size: 15),
                label: Text(isKannada ? 'ಲೈವ್ ಟ್ರ್ಯಾಕ್' : 'Track live'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.brandPrimary,
                  foregroundColor: AppTheme.textInverse,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  textStyle: GoogleFonts.dmSans(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              if (stops.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (isExpanded) {
                        _expandedBusKeys.remove(key);
                      } else {
                        _expandedBusKeys.add(key);
                      }
                    });
                  },
                  icon: Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppTheme.textPrimary,
                  ),
                  label: Text(
                    isExpanded
                        ? (isKannada ? 'ನಿಲ್ದಾಣಗಳನ್ನು ಮರೆಮಾಡಿ' : 'Hide stops')
                        : (isKannada
                            ? '$stopCount ನಿಲ್ದಾಣಗಳನ್ನು ವೀಕ್ಷಿಸಿ'
                            : 'View $stopCount stops'),
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: const Size(0, 34),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Set crowd alarm',
                icon: const Icon(Icons.notifications_none_rounded,
                    size: 20, color: AppTheme.brandPrimary),
                onPressed: () {
                  showCrowdAlarmConfigModal(
                    context,
                    routeCode: routeCode,
                    stopName: widget.stop.name,
                  );
                },
              ),
            ],
          ),

          // Expandable Complete Official BMTC Ordered Stop Sequence
          if (isExpanded && stops.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDim,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < stops.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == stopIndex ||
                                      stops[i].toLowerCase() ==
                                          widget.stop.name.toLowerCase()
                                  ? AppTheme.brandPrimary
                                  : (i == 0 || i == stops.length - 1
                                      ? AppTheme.textPrimary
                                      : AppTheme.borderContrast),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              stops[i],
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                fontWeight: (i == stopIndex ||
                                        stops[i].toLowerCase() ==
                                            widget.stop.name.toLowerCase())
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: (i == stopIndex ||
                                        stops[i].toLowerCase() ==
                                            widget.stop.name.toLowerCase())
                                    ? AppTheme.brandPrimary
                                    : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (i == stopIndex ||
                              stops[i].toLowerCase() ==
                                  widget.stop.name.toLowerCase())
                            Text(
                              'This stop',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandPrimary,
                              ),
                            ),
                        ],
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
}
