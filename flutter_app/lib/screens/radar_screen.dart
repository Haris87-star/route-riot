import 'bus_stops_directory_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fmap;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as latlng;
import '../core/theme/app_theme.dart';
import '../models/transit_unit_model.dart';
import '../providers/transit_provider.dart';
import '../services/location_service.dart';
import '../widgets/crowd_alarm_modal.dart';
import '../widgets/stop_buses_sheet.dart';

/// Screen 3: High-Precision Multi-Modal Google Transit Map
/// Features:
/// 1. Interactive Transit Boarding Hubs across ALL 38 Bengaluru stations.
/// 2. Automated GPS detection on open with nearest hub calculation.
/// 3. Tabbed Map Section: "Nearby & Upcoming Buses", "All Connected Routes", "Boarding Bays".
/// 4. 100% Free Route Riot Dark Civic map (zero API keys required, zero billing blocks).
/// 5. Dynamic city-wide multi-modal fleet arranged by passenger proximity.
class RadarScreen extends ConsumerStatefulWidget {
  const RadarScreen({super.key});

  @override
  ConsumerState<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends ConsumerState<RadarScreen>
    with SingleTickerProviderStateMixin {
  final fmap.MapController _flutterMapController = fmap.MapController();
  gmaps.GoogleMapController? _googleMapController;

  String _selectedUnitId = 'BMTC_356C_VAJRA';
  bool _isLocating = false;
  bool _isInspectorExpanded = false;
  bool _showTrackedStops = false;
  int _activeInspectorTab =
      0; // 0: Nearby & Upcoming, 1: Connected Routes, 2: Boarding Bays
  double _currentZoom = 13.5;
  double? _viewMinLat;
  double? _viewMaxLat;
  double? _viewMinLng;
  double? _viewMaxLng;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Automatically detect commuter's GPS / network location on initial load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAcquireLocation();
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _googleMapController?.dispose();
    super.dispose();
  }

  void _centerOnCoordinate(double lat, double lng, {double zoom = 14.5}) {
    setState(() {
      _currentZoom = zoom;
    });

    try {
      _flutterMapController.move(latlng.LatLng(lat, lng), zoom);
    } catch (_) {}

    if (_googleMapController != null) {
      _googleMapController!.animateCamera(
        gmaps.CameraUpdate.newCameraPosition(
          gmaps.CameraPosition(target: gmaps.LatLng(lat, lng), zoom: zoom),
        ),
      );
    }
  }

  Future<void> _handleAcquireLocation() async {
    setState(() => _isLocating = true);
    await ref.read(userLocationProvider.notifier).refreshGpsLocation();
    setState(() => _isLocating = false);

    if (mounted) {
      final loc = ref.read(userLocationProvider);
      _centerOnCoordinate(loc.latitude, loc.longitude, zoom: 15.0);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.surfaceCard,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.gps_fixed_rounded,
                  color: AppTheme.brandCyan, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${loc.sourceBadge}: ${loc.nearestLandmark}',
                  style: GoogleFonts.spaceGrotesk(
                    color: AppTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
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
              height: MediaQuery.of(context).size.height * 0.74,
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
                        'SELECT TRANSIT HUB / BOARDING BAY (118 STOPS)',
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
                            'Open Full 118 Bus Stops Directory Screen',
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
                            ref
                                .read(userLocationProvider.notifier)
                                .setPresetLocation(stop);
                            ref.read(activeViewingHubProvider.notifier).state =
                                stop;
                            _centerOnCoordinate(stop.latitude, stop.longitude,
                                zoom: 15.0);
                            Navigator.pop(ctx);
                            showStopBusesSheet(context, stop: stop);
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

  void _showApiKeyConfigDialog(BuildContext context) {
    final currentKey = ref.read(googleMapsApiKeyProvider);
    final controller = TextEditingController(text: currentKey);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.key_rounded,
                color: AppTheme.brandPrimary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Google Maps API Key',
              style: GoogleFonts.spaceGrotesk(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Route Riot renders Google Maps Road, Satellite, and Dark Civic tiles out of the box with zero configuration.',
              style: GoogleFonts.dmSans(
                  fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter your custom Google Cloud API key if you want to use the native Google Maps vector engine:',
              style:
                  GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              style: GoogleFonts.spaceGrotesk(
                  fontSize: 12.5, color: AppTheme.textPrimary),
              decoration: InputDecoration(
                hintText: 'AIzaSy...',
                hintStyle: GoogleFonts.spaceGrotesk(
                    fontSize: 12, color: AppTheme.textMuted),
                filled: true,
                fillColor: AppTheme.voidCanvas,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newKey = controller.text.trim();
              ref.read(googleMapsApiKeyProvider.notifier).state = newKey;
              if (newKey.isNotEmpty) {
                ref.read(mapDisplayModeProvider.notifier).state =
                    'GOOGLE_VECTOR';
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandPrimary),
            child: const Text('Save & Apply'),
          ),
        ],
      ),
    );
  }

  void _showMapLayerPicker(BuildContext context) {
    final currentTileStyle = ref.read(mapTileStyleProvider);
    final currentEngine = ref.read(mapDisplayModeProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: const BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          border:
              Border(top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                    color: AppTheme.borderContrast,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Text(
              'SELECT MAP LAYER & STYLE',
              style: GoogleFonts.spaceGrotesk(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 12),
            _buildLayerOption(
              ctx,
              title: 'Route Riot Dark Civic',
              subtitle: '100% Free dark transit styling (Zero API key needed)',
              icon: Icons.dark_mode_rounded,
              isSelected: currentEngine == 'FLUTTER_TILES' &&
                  currentTileStyle == 'DARK_CIVIC',
              onTap: () {
                ref.read(mapDisplayModeProvider.notifier).state =
                    'FLUTTER_TILES';
                ref.read(mapTileStyleProvider.notifier).state = 'DARK_CIVIC';
                Navigator.pop(ctx);
              },
            ),
            _buildLayerOption(
              ctx,
              title: 'Google Maps Roadmap',
              subtitle: 'Authentic Google street, traffic and transit network',
              icon: Icons.map_rounded,
              isSelected: currentEngine == 'FLUTTER_TILES' &&
                  currentTileStyle == 'GOOGLE_ROADMAP',
              onTap: () {
                ref.read(mapDisplayModeProvider.notifier).state =
                    'FLUTTER_TILES';
                ref.read(mapTileStyleProvider.notifier).state =
                    'GOOGLE_ROADMAP';
                Navigator.pop(ctx);
              },
            ),
            _buildLayerOption(
              ctx,
              title: 'Google Satellite Hybrid',
              subtitle: 'High-res Google aerial imagery with street labels',
              icon: Icons.satellite_alt_rounded,
              isSelected: currentEngine == 'FLUTTER_TILES' &&
                  currentTileStyle == 'GOOGLE_SATELLITE',
              onTap: () {
                ref.read(mapDisplayModeProvider.notifier).state =
                    'FLUTTER_TILES';
                ref.read(mapTileStyleProvider.notifier).state =
                    'GOOGLE_SATELLITE';
                Navigator.pop(ctx);
              },
            ),
            _buildLayerOption(
              ctx,
              title: 'Google Maps Vector SDK',
              subtitle: 'Native client vector engine (requires custom API key)',
              icon: Icons.layers_rounded,
              isSelected: currentEngine == 'GOOGLE_VECTOR',
              onTap: () {
                ref.read(mapDisplayModeProvider.notifier).state =
                    'GOOGLE_VECTOR';
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLayerOption(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.brandPrimary.withValues(alpha: 0.2)
              : AppTheme.surfaceDim,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color:
                  isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast),
        ),
        child: Icon(icon,
            size: 18,
            color: isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary),
      ),
      title: Text(
        title,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          color: isSelected ? AppTheme.brandPrimary : AppTheme.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.textSecondary),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded,
              color: AppTheme.brandPrimary, size: 18)
          : null,
    );
  }

  void _showSeatReservationSheet(BuildContext context, TransitUnitModel unit) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        String selectedBerth = '14A';
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          decoration: const BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            border:
                Border(top: BorderSide(color: AppTheme.brandPrimary, width: 2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                      color: AppTheme.borderContrast,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: unit.primaryColor.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: unit.primaryColor.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          unit.unitCode,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: unit.primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'RESERVE SEAT / TOKEN',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.statusAvailable.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${unit.availableSeats} AVAILABLE',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.statusAvailable,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${unit.operatorLabel} • ${unit.modelName}',
                style: GoogleFonts.spaceGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary),
              ),
              Text(
                unit.corridorTitle,
                style: GoogleFonts.dmSans(
                    fontSize: 11.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDim,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined,
                        size: 15, color: AppTheme.brandPrimary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '90s lock timer starts upon confirmation. Digital token is backed by BMTC Namma Pass.',
                        style: GoogleFonts.dmSans(
                            fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10)),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                      label: Text('Confirm Berth $selectedBerth'),
                      onPressed: () {
                        ref
                            .read(seatReservationProvider.notifier)
                            .selectSeat(selectedBerth);
                        ref
                            .read(seatReservationProvider.notifier)
                            .confirmReservation();
                        Navigator.pop(ctx);
                        context.push('/passes');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.brandPrimary,
                        foregroundColor: AppTheme.textInverse,
                        padding: const EdgeInsets.symmetric(vertical: 10),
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
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    // Load all 10,127 official Bengaluru BMTC bus stops into memory
    ref.watch(allBengaluruStopsProvider);
    final userLoc = ref.watch(userLocationProvider);
    final activeFilter = ref.watch(multiModalFilterProvider);
    final allUnits = ref.watch(multiModalTransitFleetProvider);
    final filteredUnits = ref.watch(filteredMultiModalFleetProvider);
    final nearbyBuses = ref.watch(nearbyUpcomingBusesProvider);
    final mapEngine = ref.watch(mapDisplayModeProvider);
    final tileStyle = ref.watch(mapTileStyleProvider);
    final activeHub = ref.watch(activeViewingHubProvider);

    final TransitUnitModel selectedUnit = allUnits.isNotEmpty
        ? allUnits.firstWhere(
            (u) => u.id == _selectedUnitId,
            orElse: () => allUnits.first,
          )
        : TransitUnitModel(
            id: 'AWAITING_LIVE_BUS',
            operator: TransitOperator.bmtc,
            operatorLabel: 'Awaiting Live Bus Camera',
            unitCode: activeHub.connectedRoutes.isNotEmpty
                ? activeHub.connectedRoutes.first
                : 'BMTC',
            modelName: 'Tap any Bengaluru bus stop icon on map',
            corridorTitle: activeHub.name,
            latitude: activeHub.latitude,
            longitude: activeHub.longitude,
            speedKmH: 0.0,
            capacity: 55,
            passengerCount: 0,
            occupancyPercentage: 0.0,
            occupancyStatus: 'AWAITING_CAMERA',
            nextStopOrPlatform: activeHub.name,
            etaMinutes: 0,
            primaryColor: AppTheme.brandPrimary,
            licenseOrTrainNumber: 'NO LIVE CAM',
          );

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      body: Stack(
        children: [
          // ==========================================
          // 1. PRIMARY MAP CANVAS
          // ==========================================
          Positioned.fill(
            child: mapEngine == 'GOOGLE_VECTOR'
                ? _buildGoogleMapsVectorView(userLoc, filteredUnits)
                : _buildFlutterMapTileView(userLoc, filteredUnits, tileStyle),
          ),

          // ==========================================
          // 2. SLEEK FLOATING TOP ISLAND (DECONGESTED)
          // ==========================================
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Floating Commuter Glass Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderContrast),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          ScaleTransition(
                            scale: _pulseAnimation,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: userLoc.isGpsActive
                                    ? AppTheme.brandCyan
                                    : AppTheme.brandPrimary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (userLoc.isGpsActive
                                            ? AppTheme.brandCyan
                                            : AppTheme.brandPrimary)
                                        .withValues(alpha: 0.6),
                                    blurRadius: 6,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        userLoc.nearestLandmark,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: (userLoc.isGpsActive
                                                ? AppTheme.brandCyan
                                                : AppTheme.brandPrimary)
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        userLoc.sourceBadge,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w800,
                                          color: userLoc.isGpsActive
                                              ? AppTheme.brandCyan
                                              : AppTheme.brandPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  userLoc.formattedCoordinates,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 10,
                                    color: AppTheme.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Quick Actions: Locate Me & Station Hub Selector
                          InkWell(
                            onTap: _isLocating ? null : _handleAcquireLocation,
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceDim,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: AppTheme.borderContrast),
                              ),
                              child: _isLocating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.brandCyan),
                                    )
                                  : const Icon(Icons.my_location_rounded,
                                      size: 15, color: AppTheme.brandCyan),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => _showStationSelectorModal(context),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.brandPrimary
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: AppTheme.brandPrimary
                                        .withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.hub_rounded,
                                      size: 13, color: AppTheme.brandPrimary),
                                  const SizedBox(width: 4),
                                  Text(
                                    isKannada ? 'ಹಬ್‌ಗಳು (38)' : 'Hubs (38)',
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
                    ),
                    const SizedBox(height: 6),

                    // Micro-Pills Agency Rail (BMTC, KSRTC, Metro, Train)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildMicroFilterChip(
                              'ALL',
                              isKannada
                                  ? 'ಎಲ್ಲಾ (${allUnits.length})'
                                  : 'All (${allUnits.length})',
                              Icons.dashboard_rounded,
                              activeFilter),
                          const SizedBox(width: 5),
                          _buildMicroFilterChip(
                              'BMTC',
                              'BMTC (${allUnits.where((u) => u.operator == TransitOperator.bmtc).length})',
                              Icons.directions_bus_rounded,
                              activeFilter),
                          const SizedBox(width: 5),
                          _buildMicroFilterChip(
                              'KSRTC',
                              isKannada ? 'ಕೆಎಸ್ಆರ್ಟಿಸಿ (2)' : 'KSRTC (2)',
                              Icons.airport_shuttle_rounded,
                              activeFilter),
                          const SizedBox(width: 5),
                          _buildMicroFilterChip(
                              'METRO',
                              isKannada ? 'ಮೆಟ್ರೋ (4)' : 'Metro (4)',
                              Icons.subway_rounded,
                              activeFilter),
                          const SizedBox(width: 5),
                          _buildMicroFilterChip(
                              'TRAIN',
                              isKannada ? 'ರೈಲು (2)' : 'Train (2)',
                              Icons.train_rounded,
                              activeFilter),
                          const SizedBox(width: 5),
                          _buildMicroFilterChip(
                              'INTERCHANGE',
                              isKannada ? 'ಹಬ್‌ಗಳು (38)' : 'Hubs (38)',
                              Icons.hub_rounded,
                              activeFilter),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2.5 Heatmap Live Legend Pill
          if (ref.watch(showCrowdHeatmapProvider))
            Positioned(
              left: 12,
              top: 146,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderContrast),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 6),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.whatshot_rounded,
                        size: 13, color: Color(0xFFEF4444)),
                    const SizedBox(width: 6),
                    Text(
                      'CORRIDOR CROWD:',
                      style: GoogleFonts.spaceGrotesk(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    _buildLegendDot(const Color(0xFF10B981), '<45% Low'),
                    const SizedBox(width: 6),
                    _buildLegendDot(const Color(0xFFF59E0B), '45-75% Med'),
                    const SizedBox(width: 6),
                    _buildLegendDot(const Color(0xFFEF4444), '>75% Crush'),
                  ],
                ),
              ),
            ),

          // ==========================================
          // 3. FLOATING COMPACT MAP CONTROLS (RIGHT)
          // ==========================================
          Positioned(
            right: 12,
            bottom: _isInspectorExpanded ? 290 : 130,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildCompactMapBtn(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom In',
                  onTap: () {
                    _centerOnCoordinate(
                      _flutterMapController.camera.center.latitude,
                      _flutterMapController.camera.center.longitude,
                      zoom: _currentZoom + 1.0,
                    );
                  },
                ),
                const SizedBox(height: 6),
                _buildCompactMapBtn(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom Out',
                  onTap: () {
                    _centerOnCoordinate(
                      _flutterMapController.camera.center.latitude,
                      _flutterMapController.camera.center.longitude,
                      zoom: _currentZoom - 1.0,
                    );
                  },
                ),
                const SizedBox(height: 6),
                _buildCompactMapBtn(
                  icon: Icons.layers_rounded,
                  tooltip: 'Map Layer & Style',
                  color: AppTheme.brandPrimary,
                  onTap: () => _showMapLayerPicker(context),
                ),
                const SizedBox(height: 6),
                _buildCompactMapBtn(
                  icon: Icons.whatshot_rounded,
                  tooltip: 'Corridor Crowd Heatmap',
                  color: ref.watch(showCrowdHeatmapProvider)
                      ? const Color(0xFFEF4444)
                      : AppTheme.textMuted,
                  onTap: () {
                    final curr = ref.read(showCrowdHeatmapProvider);
                    ref.read(showCrowdHeatmapProvider.notifier).state = !curr;
                  },
                ),
                const SizedBox(height: 6),
                _buildCompactMapBtn(
                  icon: Icons.key_rounded,
                  tooltip: 'Google Maps API Key',
                  onTap: () => _showApiKeyConfigDialog(context),
                ),
              ],
            ),
          ),

          // ==========================================
          // 4. LIVE TRACKED BUS CARD OR BOTTOM INSPECTOR
          // ==========================================
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: ref.watch(liveTrackedRouteProvider).isActive
                ? _buildLiveTrackedBusCard(
                    context, ref.watch(liveTrackedRouteProvider))
                : _buildTabbedInspectorSheet(
                    context, selectedUnit, nearbyBuses, allUnits, activeHub),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BULLETPROOF FLUTTER MAP TILE VIEW
  // ==========================================
  Widget _buildFlutterMapTileView(
    UserLocationState userLoc,
    List<TransitUnitModel> units,
    String tileStyle,
  ) {
    String tileUrl;
    List<String> subdomains = const ['mt0', 'mt1', 'mt2', 'mt3'];

    switch (tileStyle) {
      case 'GOOGLE_SATELLITE':
        tileUrl = 'https://{s}.google.com/vt/lyrs=y&x={x}&y={y}&z={z}';
        break;
      case 'DARK_CIVIC':
        // Zero-API-key 100% free open CartoCDN endpoint
        tileUrl = 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png';
        subdomains = const ['a', 'b', 'c', 'd'];
        break;
      case 'GOOGLE_ROADMAP':
      default:
        tileUrl = 'https://{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}';
        break;
    }

    final List<fmap.Marker> markers = [];

    // 1. Commuter Cyan Pulse Beacon
    markers.add(
      fmap.Marker(
        point: latlng.LatLng(userLoc.latitude, userLoc.longitude),
        width: 60,
        height: 60,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.brandCyan.withValues(alpha: 0.16),
                border: Border.all(
                    color: AppTheme.brandCyan.withValues(alpha: 0.4),
                    width: 1.5),
              ),
            ),
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: AppTheme.brandCyan,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.brandCyan.withValues(alpha: 0.7),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.person_pin_circle_rounded,
                      size: 10, color: Color(0xFF0F131C)),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // 2. All 10,127 Bengaluru BMTC Bus Stop Icons (60fps Viewport-Indexed Spatial Query)
    final double minLat = _viewMinLat ?? (userLoc.latitude - 0.035);
    final double maxLat = _viewMaxLat ?? (userLoc.latitude + 0.035);
    final double minLng = _viewMinLng ?? (userLoc.longitude - 0.035);
    final double maxLng = _viewMaxLng ?? (userLoc.longitude + 0.035);
    final visibleStops = BengaluruStopsRegistry.stopsInViewport(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
      maxMarkers: _currentZoom >= 15.0 ? 220 : 140,
    );

    for (final hub in visibleStops) {
      final isCurrentHub = (userLoc.latitude - hub.latitude).abs() < 0.001 &&
          (userLoc.longitude - hub.longitude).abs() < 0.001;

      markers.add(
        fmap.Marker(
          point: latlng.LatLng(hub.latitude, hub.longitude),
          width: isCurrentHub ? 38 : 28,
          height: isCurrentHub ? 38 : 28,
          child: GestureDetector(
            onTap: () {
              ref.read(userLocationProvider.notifier).setPresetLocation(hub);
              ref.read(activeViewingHubProvider.notifier).state = hub;
              _centerOnCoordinate(hub.latitude, hub.longitude,
                  zoom: _currentZoom < 15.2 ? 15.2 : _currentZoom);
              showStopBusesSheet(context, stop: hub);
            },
            child: Tooltip(
              message: '${hub.name} (${hub.connectedRoutes.length} routes)',
              child: Container(
                decoration: BoxDecoration(
                  color: isCurrentHub ? AppTheme.brandPrimary : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isCurrentHub ? Colors.white : AppTheme.brandPrimary,
                    width: isCurrentHub ? 2.5 : 1.5,
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.directions_bus_rounded,
                    size: isCurrentHub ? 17 : 13,
                    color: isCurrentHub ? Colors.white : AppTheme.brandPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 3. Multi-Modal Fleet Markers (BMTC Live GPS & Vision Cameras) with Viewport Culling for 60-120fps Smooth Non-Lag Rendering
    final visibleUnits = units.where((u) {
      if (u.id == _selectedUnitId) return true;
      return u.latitude >= minLat - 0.03 &&
          u.latitude <= maxLat + 0.03 &&
          u.longitude >= minLng - 0.03 &&
          u.longitude <= maxLng + 0.03;
    }).take(120);

    for (final unit in visibleUnits) {
      final isSelected = unit.id == _selectedUnitId;
      markers.add(
        fmap.Marker(
          point: latlng.LatLng(unit.latitude, unit.longitude),
          width: isSelected ? 48 : 38,
          height: isSelected ? 48 : 38,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedUnitId = unit.id;
              });
              _centerOnCoordinate(unit.latitude, unit.longitude, zoom: 14.8);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: unit.primaryColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? Colors.white
                      : Colors.black.withValues(alpha: 0.6),
                  width: isSelected ? 2.5 : 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: unit.primaryColor
                        .withValues(alpha: isSelected ? 0.75 : 0.45),
                    blurRadius: isSelected ? 10 : 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(unit.icon,
                        size: isSelected ? 15 : 12, color: Colors.white),
                    Text(
                      unit.unitCode.split(' ').first.split('-').first,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: isSelected ? 8.5 : 7.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 4. Multi-Modal Transit Polylines + Active Live-Tracked Official BMTC Route Polyline
    final trackedRoute = ref.watch(liveTrackedRouteProvider);
    final showHeatmap = ref.watch(showCrowdHeatmapProvider);
    final heatmapCorridors =
        ref.watch(corridorsHeatmapProvider).valueOrNull ?? const [];
    final List<fmap.Polyline> polylines = [];

    // Feature 2: Arterial Corridor Crowding Heatmap Polyline Overlays
    if (showHeatmap && heatmapCorridors.isNotEmpty) {
      for (final c in heatmapCorridors) {
        final pts = (c['points'] as List?) ?? const [];
        final List<latlng.LatLng> heatPts = [];
        for (final p in pts) {
          if (p is Map && p['lat'] != null && p['lng'] != null) {
            heatPts.add(latlng.LatLng(
                (p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()));
          }
        }
        if (heatPts.length >= 2) {
          final hexStr =
              c['color_hex']?.toString().replaceFirst('#', '') ?? '10B981';
          final Color heatColor = Color(int.parse('FF$hexStr', radix: 16));
          // Translucent wide glow buffer + Solid core track
          polylines.add(
            fmap.Polyline(
              points: heatPts,
              color: heatColor.withValues(alpha: 0.32),
              strokeWidth: 8.5,
            ),
          );
          polylines.add(
            fmap.Polyline(
              points: heatPts,
              color: heatColor,
              strokeWidth: 4.2,
            ),
          );
        }
      }
    }

    if (trackedRoute.isActive && trackedRoute.trackData != null) {
      final rawStops = (trackedRoute.trackData!['stops'] as List?) ?? const [];
      final List<latlng.LatLng> routePoints = [];
      for (final s in rawStops) {
        if (s is! Map) continue;
        final lat = (s['latitude'] as num?)?.toDouble();
        final lng = (s['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          final pt = latlng.LatLng(lat, lng);
          routePoints.add(pt);
          markers.add(
            fmap.Marker(
              point: pt,
              width: 14,
              height: 14,
              child: Tooltip(
                message: s['name']?.toString() ?? '',
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: AppTheme.brandPrimary, width: 2.5),
                  ),
                ),
              ),
            ),
          );
        }
      }
      if (routePoints.length >= 2) {
        polylines.add(
          fmap.Polyline(
            points: routePoints,
            color: AppTheme.brandPrimary,
            strokeWidth: 4.5,
          ),
        );
      }

      // Live moving GPS bus marker(s) for the tracked official BMTC route
      final liveGpsBuses =
          (trackedRoute.trackData!['live_gps_buses'] as List?) ?? const [];
      for (final rawBus in liveGpsBuses) {
        if (rawBus is! Map) continue;
        final lat = (rawBus['latitude'] as num?)?.toDouble();
        final lng = (rawBus['longitude'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        final routeLabel =
            rawBus['route_code']?.toString() ?? trackedRoute.routeCode ?? 'BUS';
        final spd = (rawBus['speed_kmh'] as num?)?.toDouble() ?? 0.0;
        markers.add(
          fmap.Marker(
            point: latlng.LatLng(lat, lng),
            width: 64,
            height: 44,
            child: Tooltip(
              message:
                  '$routeLabel · ${spd.toStringAsFixed(0)} km/h · ${rawBus['current_stop'] ?? 'En route'}',
              child: ScaleTransition(
                scale: _pulseAnimation,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.brandPrimary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.directions_bus_rounded,
                          size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          routeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    if (polylines.isEmpty) {
      polylines.addAll([
        fmap.Polyline(
          points: const [
            latlng.LatLng(12.9050, 77.4800),
            latlng.LatLng(12.9400, 77.5300),
            latlng.LatLng(12.9772, 77.5713),
            latlng.LatLng(12.9750, 77.6050),
            latlng.LatLng(12.9800, 77.6400),
            latlng.LatLng(12.9850, 77.6650),
            latlng.LatLng(12.9982, 77.7610),
          ],
          color: AppTheme.brandSecondary,
          strokeWidth: 4.0,
        ),
        fmap.Polyline(
          points: const [
            latlng.LatLng(13.0450, 77.5000),
            latlng.LatLng(13.0232, 77.5503),
            latlng.LatLng(12.9772, 77.5713),
            latlng.LatLng(12.9298, 77.5830),
            latlng.LatLng(12.9177, 77.5734),
            latlng.LatLng(12.8700, 77.5500),
          ],
          color: const Color(0xFF22C55E),
          strokeWidth: 4.0,
        ),
        fmap.Polyline(
          points: const [
            latlng.LatLng(12.9210, 77.5800),
            latlng.LatLng(12.9135, 77.6101),
            latlng.LatLng(12.9172, 77.6228),
            latlng.LatLng(12.8850, 77.6400),
            latlng.LatLng(12.8450, 77.6650),
            latlng.LatLng(12.8150, 77.6850),
          ],
          color: const Color(0xFFFACC15),
          strokeWidth: 4.0,
        ),
      ]);
    }

    return fmap.FlutterMap(
      mapController: _flutterMapController,
      options: fmap.MapOptions(
        initialCenter: latlng.LatLng(userLoc.latitude, userLoc.longitude),
        initialZoom: _currentZoom,
        minZoom: 10.0,
        maxZoom: 18.0,
        interactionOptions: const fmap.InteractionOptions(
          flags: fmap.InteractiveFlag.all,
        ),
        onPositionChanged: (pos, hasGesture) {
          final b = pos.visibleBounds;
          final z = pos.zoom;
          if (_viewMinLat == null ||
              (b.south - _viewMinLat!).abs() > 0.004 ||
              (b.west - _viewMinLng!).abs() > 0.004 ||
              (z - _currentZoom).abs() > 0.4) {
            setState(() {
              _currentZoom = z;
              _viewMinLat = b.south;
              _viewMaxLat = b.north;
              _viewMinLng = b.west;
              _viewMaxLng = b.east;
            });
          }
        },
      ),
      children: [
        fmap.TileLayer(
          urlTemplate: tileUrl,
          subdomains: subdomains,
          userAgentPackageName: 'com.routeriot.transit',
        ),
        fmap.PolylineLayer(polylines: polylines),
        fmap.MarkerLayer(markers: markers),
      ],
    );
  }

  // ==========================================
  // NATIVE GOOGLE MAPS VECTOR ENGINE
  // ==========================================
  Widget _buildGoogleMapsVectorView(
    UserLocationState userLoc,
    List<TransitUnitModel> units,
  ) {
    final Set<gmaps.Marker> markers = {};
    final Set<gmaps.Polyline> polylines = {};

    markers.add(
      gmaps.Marker(
        markerId: const gmaps.MarkerId('commuter_pos'),
        position: gmaps.LatLng(userLoc.latitude, userLoc.longitude),
        icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueCyan),
        infoWindow: gmaps.InfoWindow(
          title: '[YOU] Commuter Location',
          snippet: userLoc.nearestLandmark,
        ),
      ),
    );

    // 2. All 10,127 Bengaluru BMTC Bus Stop Icons (Viewport-Indexed Google Maps Markers)
    final double gMinLat = _viewMinLat ?? (userLoc.latitude - 0.035);
    final double gMaxLat = _viewMaxLat ?? (userLoc.latitude + 0.035);
    final double gMinLng = _viewMinLng ?? (userLoc.longitude - 0.035);
    final double gMaxLng = _viewMaxLng ?? (userLoc.longitude + 0.035);
    final gVisibleStops = BengaluruStopsRegistry.stopsInViewport(
      minLat: gMinLat,
      maxLat: gMaxLat,
      minLng: gMinLng,
      maxLng: gMaxLng,
      maxMarkers: 160,
    );
    for (final hub in gVisibleStops) {
      markers.add(
        gmaps.Marker(
          markerId: gmaps.MarkerId('hub_${hub.id}'),
          position: gmaps.LatLng(hub.latitude, hub.longitude),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
              gmaps.BitmapDescriptor.hueAzure),
          infoWindow: gmaps.InfoWindow(
            title: '[BUS STOP] ${hub.name}',
            snippet:
                '${hub.connectedRoutes.length} routes • Tap for live bus detection & crowd prediction',
          ),
          onTap: () {
            ref.read(userLocationProvider.notifier).setPresetLocation(hub);
            ref.read(activeViewingHubProvider.notifier).state = hub;
            _centerOnCoordinate(hub.latitude, hub.longitude, zoom: 15.2);
            showStopBusesSheet(context, stop: hub);
          },
        ),
      );
    }

    final visibleUnits = units.where((u) {
      if (u.id == _selectedUnitId) return true;
      return (u.latitude - userLoc.latitude).abs() < 0.08 &&
          (u.longitude - userLoc.longitude).abs() < 0.08;
    }).take(120);

    for (final unit in visibleUnits) {
      double hue = gmaps.BitmapDescriptor.hueOrange;
      if (unit.operator == TransitOperator.metro) {
        hue = gmaps.BitmapDescriptor.hueGreen;
      }
      if (unit.operator == TransitOperator.ksrtc) {
        hue = gmaps.BitmapDescriptor.hueRose;
      }
      if (unit.operator == TransitOperator.train) {
        hue = gmaps.BitmapDescriptor.hueAzure;
      }

      markers.add(
        gmaps.Marker(
          markerId: gmaps.MarkerId(unit.id),
          position: gmaps.LatLng(unit.latitude, unit.longitude),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(hue),
          onTap: () {
            setState(() => _selectedUnitId = unit.id);
          },
          infoWindow: gmaps.InfoWindow(
            title: '${unit.unitCode} (${unit.operatorBadge})',
            snippet: '${unit.corridorTitle} • Next: ${unit.nextStopOrPlatform}',
          ),
        ),
      );
    }

    final trackedRoute = ref.watch(liveTrackedRouteProvider);
    final showHeatmap = ref.watch(showCrowdHeatmapProvider);
    final heatmapCorridors =
        ref.watch(corridorsHeatmapProvider).valueOrNull ?? const [];

    // Feature 2: Arterial Corridor Crowding Heatmap for Google Maps
    if (showHeatmap && heatmapCorridors.isNotEmpty) {
      for (final c in heatmapCorridors) {
        final pts = (c['points'] as List?) ?? const [];
        final List<gmaps.LatLng> gHeatPts = [];
        for (final p in pts) {
          if (p is Map && p['lat'] != null && p['lng'] != null) {
            gHeatPts.add(gmaps.LatLng(
                (p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()));
          }
        }
        if (gHeatPts.length >= 2) {
          final hexStr =
              c['color_hex']?.toString().replaceFirst('#', '') ?? '10B981';
          final Color heatColor = Color(int.parse('FF$hexStr', radix: 16));
          polylines.add(
            gmaps.Polyline(
              polylineId: gmaps.PolylineId('heat_${c['corridor_id']}'),
              points: gHeatPts,
              color: heatColor,
              width: 6,
            ),
          );
        }
      }
    }

    if (trackedRoute.isActive && trackedRoute.trackData != null) {
      final rawStops = (trackedRoute.trackData!['stops'] as List?) ?? const [];
      final List<gmaps.LatLng> gPts = [];
      for (final s in rawStops) {
        if (s is! Map) continue;
        final lat = (s['latitude'] as num?)?.toDouble();
        final lng = (s['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          gPts.add(gmaps.LatLng(lat, lng));
        }
      }
      if (gPts.length >= 2) {
        polylines.add(
          gmaps.Polyline(
            polylineId: gmaps.PolylineId('tracked_${trackedRoute.routeCode}'),
            points: gPts,
            color: AppTheme.brandPrimary,
            width: 5,
          ),
        );
      }
      final liveGpsBuses =
          (trackedRoute.trackData!['live_gps_buses'] as List?) ?? const [];
      for (final rawBus in liveGpsBuses) {
        if (rawBus is! Map) continue;
        final lat = (rawBus['latitude'] as num?)?.toDouble();
        final lng = (rawBus['longitude'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        markers.add(
          gmaps.Marker(
            markerId: gmaps.MarkerId(
                'live_gps_${rawBus['bus_id'] ?? trackedRoute.routeCode}'),
            position: gmaps.LatLng(lat, lng),
            icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                gmaps.BitmapDescriptor.hueBlue),
            infoWindow: gmaps.InfoWindow(
              title:
                  'BMTC ${rawBus['route_code'] ?? trackedRoute.routeCode} (Live GPS)',
              snippet:
                  'Near ${rawBus['current_stop'] ?? 'En route'} • ${rawBus['speed_kmh'] ?? 0} km/h',
            ),
          ),
        );
      }
    }

    return gmaps.GoogleMap(
      initialCameraPosition: gmaps.CameraPosition(
        target: gmaps.LatLng(userLoc.latitude, userLoc.longitude),
        zoom: _currentZoom,
      ),
      onMapCreated: (c) => _googleMapController = c,
      markers: markers,
      polylines: polylines,
      myLocationEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: true,
    );
  }

  // ==========================================
  // HANDCRAFTED LIVE TRACKED BMTC BUS CARD
  // ==========================================
  Widget _buildLiveTrackedBusCard(
      BuildContext context, LiveTrackedRouteState tracked) {
    final data = tracked.trackData;
    final routeCode =
        data?['route_code']?.toString() ?? tracked.routeCode ?? '';
    final origin = data?['origin']?.toString() ?? '';
    final destination = data?['destination']?.toString() ?? '';
    final serviceType = data?['service_type']?.toString() ?? 'BMTC Bus';
    final firstBus = data?['first_bus']?.toString() ?? '';
    final lastBus = data?['last_bus']?.toString() ?? '';
    final nextDeps = ((data?['next_departures'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final stops =
        ((data?['stops'] as List?) ?? const []).whereType<Map>().toList();
    final liveGpsBuses = ((data?['live_gps_buses'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final hasLiveGps = liveGpsBuses.isNotEmpty;
    final firstLiveBus = hasLiveGps ? liveGpsBuses.first : null;
    final pred = data?['crowd_prediction'] is Map
        ? data!['crowd_prediction'] as Map
        : null;
    final predPct =
        (pred?['predicted_occupancy_percentage'] as num?)?.toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderSubtle, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                          : 'Tracking BMTC $routeCode',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      firstBus.isNotEmpty
                          ? '$serviceType · ${stops.length} stops · $firstBus–$lastBus'
                          : '$serviceType · ${stops.length} stops',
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
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded,
                    size: 20, color: AppTheme.brandPrimary),
                tooltip: 'Set crowd alarm',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  showCrowdAlarmConfigModal(
                    context,
                    routeCode: routeCode,
                    stopName: tracked.boardingStop?.name ?? origin,
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: AppTheme.textPrimary),
                tooltip: 'Stop tracking',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  setState(() => _showTrackedStops = false);
                  ref.read(liveTrackedRouteProvider.notifier).stopTracking();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (tracked.isLoading && data == null)
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppTheme.brandPrimary),
                ),
                const SizedBox(width: 8),
                Text(
                  'Loading official route & live GPS...',
                  style: GoogleFonts.dmSans(
                      fontSize: 12.5, color: AppTheme.textSecondary),
                ),
              ],
            )
          else ...[
            // Live GPS status strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceDim,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: hasLiveGps
                          ? AppTheme.statusAvailable
                          : AppTheme.brandPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasLiveGps
                          ? 'Live GPS · Near ${firstLiveBus!['current_stop'] ?? 'En route'} · ${(firstLiveBus['speed_kmh'] as num?)?.toStringAsFixed(0) ?? '0'} km/h'
                          : (nextDeps.isNotEmpty
                              ? 'Next BMTC departures: ${nextDeps.take(3).join(', ')} (live GPS standby)'
                              : 'Route active · Waiting for live bus GPS'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (hasLiveGps)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        final lat =
                            (firstLiveBus!['latitude'] as num?)?.toDouble();
                        final lng =
                            (firstLiveBus['longitude'] as num?)?.toDouble();
                        if (lat != null && lng != null) {
                          _centerOnCoordinate(lat, lng, zoom: 15.2);
                        }
                      },
                      child: Text(
                        'Locate',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brandPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Route Riot Crowd Forecast + Stops Toggle
            Row(
              children: [
                if (predPct != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Crowd forecast: ${predPct.toStringAsFixed(0)}%',
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.brandPrimary,
                      ),
                    ),
                  ),
                const Spacer(),
                if (stops.isNotEmpty)
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showTrackedStops = !_showTrackedStops),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      _showTrackedStops
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.route_rounded,
                      size: 16,
                      color: AppTheme.brandPrimary,
                    ),
                    label: Text(
                      _showTrackedStops
                          ? 'Hide stops'
                          : 'All stops (${stops.length})',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.brandPrimary,
                      ),
                    ),
                  ),
              ],
            ),
            if (_showTrackedStops && stops.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 165),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: stops.length,
                  itemBuilder: (ctx, i) {
                    final s = stops[i];
                    final sName = s['name']?.toString() ?? '';
                    final sLat = (s['latitude'] as num?)?.toDouble();
                    final sLng = (s['longitude'] as num?)?.toDouble();
                    final isBoarding = tracked.boardingStop != null &&
                        sName.toLowerCase() ==
                            tracked.boardingStop!.name.toLowerCase();
                    return InkWell(
                      onTap: (sLat != null && sLng != null)
                          ? () => _centerOnCoordinate(sLat, sLng, zoom: 15.5)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isBoarding
                                    ? AppTheme.brandPrimary
                                    : AppTheme.borderContrast,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                sName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  fontWeight: isBoarding
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: isBoarding
                                      ? AppTheme.brandPrimary
                                      : AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            if (isBoarding)
                              Text(
                                'Your stop',
                                style: GoogleFonts.dmSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.brandPrimary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // ==========================================
  // TABBED BOTTOM INSPECTOR SHEET
  // ==========================================
  Widget _buildTabbedInspectorSheet(
    BuildContext context,
    TransitUnitModel selectedUnit,
    List<NearbyBusSummary> nearbyBuses,
    List<TransitUnitModel> allUnits,
    GeoPoint activeHub,
  ) {
    final isKannada = ref.watch(kannadaModeProvider);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderContrast, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Inspector Tab Navigation Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _buildTabPill(
                      0,
                      isKannada
                          ? 'ಹತ್ತಿರ (${nearbyBuses.length})'
                          : 'Nearby (${nearbyBuses.length})',
                      Icons.near_me_rounded),
                  const SizedBox(width: 6),
                  _buildTabPill(
                      1,
                      isKannada
                          ? 'ಮಾರ್ಗಗಳು (${allUnits.length})'
                          : 'Routes (${allUnits.length})',
                      Icons.alt_route_rounded),
                  const SizedBox(width: 6),
                  _buildTabPill(2, isKannada ? 'ಬೇಗಳು (38)' : 'Bays (38)',
                      Icons.hub_rounded),
                ],
              ),
              InkWell(
                onTap: () => setState(
                    () => _isInspectorExpanded = !_isInspectorExpanded),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    _isInspectorExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    color: AppTheme.textMuted,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Collapsed Peek Snippet (Always Visible)
          if (!_isInspectorExpanded) ...[
            _buildCollapsedPeekRow(context, selectedUnit, nearbyBuses),
          ],

          // Expanded Content Tabs
          if (_isInspectorExpanded) ...[
            const SizedBox(height: 6),
            Divider(color: AppTheme.borderSubtle, height: 1),
            const SizedBox(height: 8),
            SizedBox(
              height: 240,
              child: _activeInspectorTab == 0
                  ? _buildNearbyUpcomingTab(nearbyBuses)
                  : (_activeInspectorTab == 1
                      ? _buildConnectedRoutesTab(allUnits)
                      : _buildBoardingBaysTab(activeHub)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabPill(int index, String label, IconData icon) {
    final isSelected = _activeInspectorTab == index;
    return InkWell(
      onTap: () {
        setState(() {
          _activeInspectorTab = index;
          _isInspectorExpanded = true;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.brandPrimary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.brandPrimary : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 12,
                color: isSelected ? AppTheme.brandPrimary : AppTheme.textMuted),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color:
                    isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollapsedPeekRow(
    BuildContext context,
    TransitUnitModel selectedUnit,
    List<NearbyBusSummary> nearbyBuses,
  ) {
    final topBus = nearbyBuses.isNotEmpty ? nearbyBuses.first.bus : null;
    final topDist =
        nearbyBuses.isNotEmpty ? nearbyBuses.first.distanceMeters : 240.0;
    final topEta = nearbyBuses.isNotEmpty
        ? nearbyBuses.first.etaMinutes
        : selectedUnit.etaMinutes;

    return InkWell(
      onTap: () => setState(() => _isInspectorExpanded = true),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
            decoration: BoxDecoration(
              color: selectedUnit.primaryColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selectedUnit.icon, size: 12, color: Colors.white),
                const SizedBox(width: 4),
                Text(
                  selectedUnit.unitCode,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  topBus != null
                      ? '${topBus.routeName}'
                      : selectedUnit.corridorTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.spaceGrotesk(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary),
                ),
                Text(
                  '${(topDist / 1000).toStringAsFixed(1)} km away • ${(topDist / 75).ceil()}m walk to bay • ${selectedUnit.speedKmH.round()} km/h',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                      fontSize: 10.5, color: AppTheme.brandCyan),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
            decoration: BoxDecoration(
              color: AppTheme.brandCyan.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              topEta == 0 ? 'ARRIVING' : '${topEta}m ETA',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppTheme.brandCyan,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // TAB 1: Nearby & Upcoming Buses for My Location with Dual Prediction
  Widget _buildNearbyUpcomingTab(List<NearbyBusSummary> nearbyBuses) {
    return ListView.separated(
      itemCount: nearbyBuses.length,
      separatorBuilder: (_, __) =>
          const Divider(color: AppTheme.borderSubtle, height: 1),
      itemBuilder: (context, idx) {
        final summary = nearbyBuses[idx];
        final b = summary.bus;
        Color crowdColor = b.occupancyPercentage < 50
            ? AppTheme.statusAvailable
            : (b.occupancyPercentage < 80
                ? AppTheme.statusModerate
                : AppTheme.statusCrush);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: AppTheme.brandPrimary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      b.routeCode ?? 'BUS',
                      style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.routeName ?? 'Bengaluru Transit Line',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary),
                        ),
                        Text(
                          '${(summary.distanceMeters / 1000).toStringAsFixed(1)} km away • ${summary.walkingMinutesToStop}m walk • ${b.speedKmH?.round() ?? 30} km/h',
                          style: GoogleFonts.dmSans(
                              fontSize: 10, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.brandCyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${summary.etaMinutes}m ETA',
                      style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brandCyan),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.center_focus_strong_rounded,
                        size: 16, color: AppTheme.brandPrimary),
                    onPressed: () {
                      if (b.latitude != null && b.longitude != null) {
                        _centerOnCoordinate(b.latitude!, b.longitude!,
                            zoom: 15.5);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // Dual Prediction Strip (YOLO26n + ByteTrack & AI ML Forecast)
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.voidCanvas,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                            color: crowdColor.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.videocam_rounded,
                              size: 10, color: AppTheme.brandPrimary),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              'YOLO26n: ${b.passengerCount}/${b.capacity} (${b.occupancyPercentage.toStringAsFixed(0)}%)',
                              style: GoogleFonts.jetBrainsMono(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: crowdColor),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.voidCanvas,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                            color: AppTheme.brandCyan.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.psychology_rounded,
                              size: 10, color: AppTheme.brandCyan),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              'AI Forecast: ${b.aiPredictedOccupancy?.toStringAsFixed(0) ?? 68}% Surge',
                              style: GoogleFonts.jetBrainsMono(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.brandCyan),
                              overflow: TextOverflow.ellipsis,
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
    );
  }

  // TAB 2: All Connected Routes for this Corridor
  Widget _buildConnectedRoutesTab(List<TransitUnitModel> allUnits) {
    return ListView.separated(
      itemCount: allUnits.length,
      separatorBuilder: (_, __) =>
          const Divider(color: AppTheme.borderSubtle, height: 1),
      itemBuilder: (context, idx) {
        final unit = allUnits[idx];
        return ListTile(
          dense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          leading: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: unit.primaryColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: unit.primaryColor),
            ),
            child: Text(
              unit.unitCode,
              style: GoogleFonts.spaceGrotesk(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: unit.primaryColor),
            ),
          ),
          title: Text(
            '${unit.originStop} ⇄ ${unit.destinationStop}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.spaceGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary),
          ),
          subtitle: Text(
            'Next: ${unit.scheduledTime} • Fare: ₹${unit.fareInRupees.round()} • ${unit.occupancyStatus} Load',
            style: GoogleFonts.dmSans(
                fontSize: 10.5, color: AppTheme.textSecondary),
          ),
          trailing: ElevatedButton(
            onPressed: () => _showSeatReservationSheet(context, unit),
            style: ElevatedButton.styleFrom(
              backgroundColor: unit.primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(50, 26),
            ),
            child: Text('Reserve',
                style: GoogleFonts.spaceGrotesk(
                    fontSize: 10, color: Colors.white)),
          ),
        );
      },
    );
  }

  // TAB 3: Boarding Bays & Hubs
  Widget _buildBoardingBaysTab(GeoPoint activeHub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.voidCanvas,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.borderContrast),
          ),
          child: Row(
            children: [
              const Icon(Icons.hub_rounded,
                  size: 16, color: AppTheme.brandPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${activeHub.name} (${activeHub.zone})',
                  style: GoogleFonts.spaceGrotesk(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            itemCount: activeHub.platforms.length,
            separatorBuilder: (_, __) =>
                const Divider(color: AppTheme.borderSubtle, height: 1),
            itemBuilder: (context, idx) {
              final platform = activeHub.platforms[idx];
              return ListTile(
                dense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                leading: const Icon(Icons.directions_walk_rounded,
                    size: 16, color: AppTheme.brandCyan),
                title: Text(
                  platform,
                  style: GoogleFonts.spaceGrotesk(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary),
                ),
                subtitle: Text(
                  'Connected lines: ${activeHub.connectedRoutes.take(4).join(', ')}',
                  style: GoogleFonts.dmSans(
                      fontSize: 10, color: AppTheme.textSecondary),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 3),
        Text(label,
            style: GoogleFonts.spaceGrotesk(
                fontSize: 8.5, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }

  Widget _buildMicroFilterChip(
      String key, String label, IconData icon, String activeKey) {
    final isSelected = key == activeKey;
    return InkWell(
      onTap: () => ref.read(multiModalFilterProvider.notifier).state = key,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.brandPrimary
              : AppTheme.surfaceCard.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.25), blurRadius: 4),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11.5,
              color: isSelected ? AppTheme.textInverse : AppTheme.brandPrimary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? AppTheme.textInverse : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactMapBtn({
    required IconData icon,
    required String tooltip,
    Color? color,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.borderContrast),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 17, color: color ?? AppTheme.textPrimary),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}
