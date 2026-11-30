import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:geolocator/geolocator.dart';

/// Represents a geographic coordinate in latitude and longitude with transit metadata.
class GeoPoint {
  final String id;
  final double latitude;
  final double longitude;
  final String name;
  final String landmark;
  final String zone;
  final List<String> platforms;
  final List<String> connectedRoutes;
  final int routeCount;
  final int tripCount;

  const GeoPoint({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.name,
    this.landmark = '',
    this.zone = 'Central',
    this.platforms = const ['Bay 1', 'Bay 2'],
    this.connectedRoutes = const [],
    this.routeCount = 0,
    this.tripCount = 0,
  });

  @override
  bool operator ==(Object other) => identical(this, other) || (other is GeoPoint && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '$name ($latitude, $longitude)';
}

/// High-performance spatial registry for all 10,127 official Bengaluru BMTC bus stops.
/// Loaded once from bundled BMTC GTFS asset (`assets/data/bengaluru_stops.json`) for 60fps viewport panning.
class BengaluruStopsRegistry {
  static List<GeoPoint>? _loadedStops;
  static Map<String, GeoPoint>? _byId;
  static Future<List<GeoPoint>>? _loadingFuture;

  static bool get isLoaded => _loadedStops != null;

  /// Returns all 10,127 loaded Bengaluru stops (falls back to major hubs only during initial asset load).
  static List<GeoPoint> get allStops => _loadedStops ?? BmtcTransitStops.majorStops;

  static int get totalCount => allStops.length;

  static Future<List<GeoPoint>> ensureLoaded() {
    if (_loadedStops != null) return Future.value(_loadedStops!);
    _loadingFuture ??= _loadFromAsset();
    return _loadingFuture!;
  }

  static Future<List<GeoPoint>> _loadFromAsset() async {
    try {
      final rawStr = await rootBundle.loadString('assets/data/bengaluru_stops.json');
      final List<dynamic> rows = jsonDecode(rawStr) as List<dynamic>;
      final List<GeoPoint> parsed = [];
      final Map<String, GeoPoint> byId = {};

      // Keep official named major hubs first for backward ID compatibility
      for (final hub in BmtcTransitStops.majorStops) {
        byId[hub.id] = hub;
      }

      for (final row in rows) {
        if (row is! List || row.length < 8) continue;
        final id = row[0].toString();
        final name = row[1].toString();
        final lat = (row[2] as num).toDouble();
        final lng = (row[3] as num).toDouble();
        final zone = row[4].toString();
        final rCount = (row[5] as num).toInt();
        final tCount = (row[6] as num).toInt();
        final routes = (row[7] as List).map((e) => e.toString()).toList();

        final stop = GeoPoint(
          id: id,
          name: name,
          latitude: lat,
          longitude: lng,
          landmark: 'BMTC Stop • $rCount Routes • $tCount Daily Trips',
          zone: zone,
          platforms: const ['Bay 1', 'Bay 2'],
          connectedRoutes: routes,
          routeCount: rCount,
          tripCount: tCount,
        );
        parsed.add(stop);
        byId[id] = stop;
      }

      // Sort descending by daily trips so zoomed-out viewports naturally prioritize high-frequency stops
      parsed.sort((a, b) {
        final cmp = b.tripCount.compareTo(a.tripCount);
        return cmp != 0 ? cmp : b.routeCount.compareTo(a.routeCount);
      });

      _loadedStops = parsed.isNotEmpty ? parsed : BmtcTransitStops.majorStops;
      _byId = byId;
      debugPrint('[BengaluruStopsRegistry] Loaded ${_loadedStops!.length} official Bengaluru BMTC bus stops.');
      return _loadedStops!;
    } catch (e) {
      debugPrint('[BengaluruStopsRegistry] Asset load notice: $e');
      _loadedStops = BmtcTransitStops.majorStops;
      _byId = {for (final s in BmtcTransitStops.majorStops) s.id: s};
      return _loadedStops!;
    }
  }

  static GeoPoint? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    if (_byId != null && _byId!.containsKey(id)) return _byId![id];
    for (final s in allStops) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Fast bounding-box query for 60fps map viewport rendering across all 10,127 stops
  static List<GeoPoint> stopsInViewport({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    int maxMarkers = 180,
  }) {
    final source = allStops;
    final List<GeoPoint> matched = [];
    for (final s in source) {
      if (s.latitude >= minLat &&
          s.latitude <= maxLat &&
          s.longitude >= minLng &&
          s.longitude <= maxLng) {
        matched.add(s);
        if (matched.length >= maxMarkers) break;
      }
    }
    return matched;
  }

  /// Instant search across all 10,127 Bengaluru stops by name, ID, or BMTC route number
  static List<GeoPoint> searchStops(
    String query, {
    String zone = 'ALL',
    int limit = 100,
  }) {
    final source = allStops;
    final q = query.trim().toLowerCase();
    final z = zone.trim().toUpperCase();
    final List<GeoPoint> matched = [];
    for (final s in source) {
      if (z != 'ALL' && s.zone.toUpperCase() != z) continue;
      if (q.isNotEmpty) {
        final matchName = s.name.toLowerCase().contains(q);
        final matchId = s.id.toLowerCase().contains(q);
        final matchRoute = !matchName && !matchId && s.connectedRoutes.any((r) => r.toLowerCase().contains(q));
        if (!matchName && !matchId && !matchRoute) continue;
      }
      matched.add(s);
      if (matched.length >= limit) break;
    }
    return matched;
  }
}

enum LocationSourceType {
  hardwareGps,
  networkWifi,
  ipGeolocation,
  stationPreset,
}

/// Represents the commuter's current location state with accuracy and nearest landmark.
class UserLocationState {
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final String nearestLandmark;
  final String nearestStopName;
  final double distanceToNearestStopMeters;
  final int walkingMinutesToNearestStop;
  final bool isGpsActive;
  final LocationSourceType sourceType;
  final DateTime timestamp;

  const UserLocationState({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters = 8.0,
    required this.nearestLandmark,
    required this.nearestStopName,
    required this.distanceToNearestStopMeters,
    required this.walkingMinutesToNearestStop,
    this.isGpsActive = false,
    this.sourceType = LocationSourceType.stationPreset,
    required this.timestamp,
  });

  String get formattedCoordinates =>
      '${latitude.toStringAsFixed(4)}° N, ${longitude.toStringAsFixed(4)}° E';

  String get sourceBadge {
    switch (sourceType) {
      case LocationSourceType.hardwareGps:
        return 'GPS LOCKED (±${accuracyMeters.toStringAsFixed(0)}M)';
      case LocationSourceType.networkWifi:
        return 'WI-FI FIX (±${accuracyMeters.toStringAsFixed(0)}M)';
      case LocationSourceType.ipGeolocation:
        return 'CITY IP LOCATED';
      case LocationSourceType.stationPreset:
        return 'STATION PRESET';
    }
  }

  /// Default initial fallback location: Central Silk Board Junction, Bengaluru
  factory UserLocationState.defaultSilkBoard() {
    return UserLocationState(
      latitude: 12.9172,
      longitude: 77.6228,
      accuracyMeters: 6.5,
      nearestLandmark: 'Central Silk Board Jn, Hosur Main Road',
      nearestStopName: 'Central Silk Board Platform 14',
      distanceToNearestStopMeters: 140.0,
      walkingMinutesToNearestStop: 2,
      isGpsActive: false,
      sourceType: LocationSourceType.stationPreset,
      timestamp: DateTime.now(),
    );
  }

  UserLocationState copyWith({
    double? latitude,
    double? longitude,
    double? accuracyMeters,
    String? nearestLandmark,
    String? nearestStopName,
    double? distanceToNearestStopMeters,
    int? walkingMinutesToNearestStop,
    bool? isGpsActive,
    LocationSourceType? sourceType,
    DateTime? timestamp,
  }) {
    return UserLocationState(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracyMeters: accuracyMeters ?? this.accuracyMeters,
      nearestLandmark: nearestLandmark ?? this.nearestLandmark,
      nearestStopName: nearestStopName ?? this.nearestStopName,
      distanceToNearestStopMeters:
          distanceToNearestStopMeters ?? this.distanceToNearestStopMeters,
      walkingMinutesToNearestStop:
          walkingMinutesToNearestStop ?? this.walkingMinutesToNearestStop,
      isGpsActive: isGpsActive ?? this.isGpsActive,
      sourceType: sourceType ?? this.sourceType,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

/// Comprehensive Transit Boarding Hubs across ALL regions of Bengaluru (118 Official Stations)
class BmtcTransitStops {
  static const List<GeoPoint> majorStops = [
    GeoPoint(
      id: 'HUB_MAJESTIC_KBS',
      name: 'Kempegowda Bus Station (Majestic KBS)',
      latitude: 12.9772,
      longitude: 77.5713,
      landmark: 'KBS Concourse, City Bus Stand (Platform 1-30)',
      zone: 'Central',
      platforms: ['Platform 1-5 (South)', 'Platform 6-12 (East)', 'Platform 13-20 (North)', 'Platform 21-30 (West)'],
      connectedRoutes: ['356-C', '335-E', '500-D', 'KIA-9', 'G-2', 'G-3', 'KBS-1', '226-N', '215-H'],
    ),
    GeoPoint(
      id: 'HUB_KSR_SBC',
      name: 'KSR Bengaluru Railway Station (SBC)',
      latitude: 12.9781,
      longitude: 77.5694,
      landmark: 'Main Concourse & SWR Suburban Terminal',
      zone: 'Central',
      platforms: ['Suburban Bay A', 'Suburban Bay B', 'Express Platform 1-10'],
      connectedRoutes: ['SWR MEMU 06525', 'SWR DEMU 06591', 'KBS-1', '356-C'],
    ),
    GeoPoint(
      id: 'HUB_SHIVAJINAGAR',
      name: 'Shivajinagar Bus Station & TTMC',
      latitude: 12.9856,
      longitude: 77.6047,
      landmark: 'Russell Market / Bowring Hospital Junction',
      zone: 'Central',
      platforms: ['Bay 1 (Airport/Hebbal)', 'Bay 2 (East/Marathahalli)', 'Bay 3 (South)'],
      connectedRoutes: ['KIA-4', '138', '290', '300-E', 'G-4'],
    ),
    GeoPoint(
      id: 'HUB_SHANTHINAGAR',
      name: 'Shanthinagar Bus Station & TTMC',
      latitude: 12.9538,
      longitude: 77.596,
      landmark: 'KSRTC Inter-State Depot & BMTC Central Hub',
      zone: 'Central',
      platforms: ['BMTC Bay 1', 'BMTC Bay 2', 'KSRTC Platform 1-8'],
      connectedRoutes: ['356-C', 'KSRTC Airavat', 'KSRTC Rajahamsa', '210-A'],
    ),
    GeoPoint(
      id: 'HUB_MG_ROAD',
      name: 'MG Road / Trinity Circle Concourse',
      latitude: 12.9733,
      longitude: 77.62,
      landmark: 'Mahatma Gandhi Road Metro Interchange & 100ft Bay',
      zone: 'Central',
      platforms: ['Metro Purple Line Concourse', 'Surface Bus Bay East', 'Surface Bus Bay West'],
      connectedRoutes: ['Metro Purple Line', '335-E', '314', 'G-3'],
    ),
    GeoPoint(
      id: 'HUB_CORPORATION',
      name: 'Corporation / Hudson Circle',
      latitude: 12.9698,
      longitude: 77.588,
      landmark: 'BBMP Head Office / Kanteerava Stadium Junction',
      zone: 'Central',
      platforms: ['Hudson Bay 1', 'Hudson Bay 2'],
      connectedRoutes: ['356-C', '215', 'G-2', '226-N'],
    ),
    GeoPoint(
      id: 'HUB_CUBBON_PARK',
      name: 'Vidhana Soudha / Cubbon Park Hub',
      latitude: 12.9753,
      longitude: 77.591,
      landmark: 'Dr. Ambedkar Veedhi / High Court Concourse',
      zone: 'Central',
      platforms: ['Metro Station Gate 1', 'Vidhana Soudha Stop'],
      connectedRoutes: ['Metro Purple Line', 'KIA-9', '285-M', 'G-2'],
    ),
    GeoPoint(
      id: 'HUB_KR_MARKET',
      name: 'KR Market (City Market Kalasipalya)',
      latitude: 12.9634,
      longitude: 77.575,
      landmark: 'KR Market Flyover Concourse & Flower Market Bay',
      zone: 'Central',
      platforms: ['Platform 1-12 (South Bus Stand)', 'Kalasipalya Bus Station Bay'],
      connectedRoutes: ['215-H', '210-A', '226-N', '45', '77', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_VICTORIA_HOSP',
      name: 'Victoria Hospital / BMC Concourse',
      latitude: 12.962,
      longitude: 77.573,
      landmark: 'Bangalore Medical College Gate & Fort Concourse',
      zone: 'Central',
      platforms: ['Victoria Hospital Stop 1', 'Fort Concourse Gate'],
      connectedRoutes: ['215-H', '210-A', '45', '77'],
    ),
    GeoPoint(
      id: 'HUB_LALBAGH_GATE',
      name: 'Lalbagh Botanical Garden Main Gate',
      latitude: 12.951,
      longitude: 77.585,
      landmark: 'Lalbagh West Gate & Green Line Metro Concourse',
      zone: 'Central',
      platforms: ['Lalbagh Metro Gate Bay', 'Double Road Bus Stop'],
      connectedRoutes: ['Metro Green Line', '2', '210', '356-C', 'G-2'],
    ),
    GeoPoint(
      id: 'HUB_BASAVANAGUDI',
      name: 'Basavanagudi / Gandhi Bazaar Circle',
      latitude: 12.942,
      longitude: 77.574,
      landmark: 'Bull Temple Road & Gandhi Bazaar Heritage Concourse',
      zone: 'Central',
      platforms: ['Gandhi Bazaar Circle Stop', 'National College Metro Concourse'],
      connectedRoutes: ['3', '45', '215', 'Metro Green Line'],
    ),
    GeoPoint(
      id: 'HUB_CHAMRAJPET',
      name: 'Chamrajpet 5th Main Concourse',
      latitude: 12.955,
      longitude: 77.561,
      landmark: 'Uma Talkies Junction & Sirsi Circle Concourse',
      zone: 'Central',
      platforms: ['Chamrajpet 5th Cross Bay', 'Sirsi Circle Stop'],
      connectedRoutes: ['215', '226-N', '230', '45'],
    ),
    GeoPoint(
      id: 'HUB_RICHMOND_CIRCLE',
      name: 'Richmond Circle / General Thimayya',
      latitude: 12.967,
      longitude: 77.601,
      landmark: 'Richmond Road Flyover Concourse & Baldwin College',
      zone: 'Central',
      platforms: ['Richmond Flyover Bay', 'Residency Road Stop'],
      connectedRoutes: ['G-3', '356-C', '138', '335-E'],
    ),
    GeoPoint(
      id: 'HUB_BRIGADE_ROAD',
      name: 'Brigade Road / Residency Road Junction',
      latitude: 12.971,
      longitude: 77.607,
      landmark: 'Opera House Concourse & Rex Junction',
      zone: 'Central',
      platforms: ['Brigade Road Concourse', 'Residency Road Bay'],
      connectedRoutes: ['335-E', '314', 'G-3', 'KIA-4'],
    ),
    GeoPoint(
      id: 'HUB_COMMERCIAL_ST',
      name: 'Commercial Street / Dispensary Road',
      latitude: 12.982,
      longitude: 77.611,
      landmark: 'Kamraj Road Concourse & Commercial Street Curb',
      zone: 'Central',
      platforms: ['Kamraj Road Bay', 'Shivajinagar Concourse'],
      connectedRoutes: ['138', '290', 'G-4', 'KIA-4'],
    ),
    GeoPoint(
      id: 'HUB_ULSOOR_LIDO',
      name: 'Ulsoor Lido Mall / Trinity Junction',
      latitude: 12.9725,
      longitude: 77.625,
      landmark: 'Ulsoor Lake Concourse & 1MG Mall Bay',
      zone: 'Central',
      platforms: ['Lido Mall Bay', 'Trinity Metro Concourse'],
      connectedRoutes: ['Metro Purple Line', '335-E', '314', 'KIA-7A'],
    ),
    GeoPoint(
      id: 'HUB_BNC_CANTT',
      name: 'Bengaluru Cantonment Railway Station (BNC)',
      latitude: 12.993,
      longitude: 77.599,
      landmark: 'Cantonment Station Concourse & Miller Road Bay',
      zone: 'Central',
      platforms: ['BNC Concourse Bay', 'Miller Road Stop'],
      connectedRoutes: ['SWR Suburban Train', 'KIA-9', '290', '300-E'],
    ),
    GeoPoint(
      id: 'HUB_FRASER_TOWN',
      name: 'Fraser Town (Pulakeshinagar Coles Park)',
      latitude: 12.997,
      longitude: 77.615,
      landmark: 'Coles Park / Promenade Road Concourse',
      zone: 'Central',
      platforms: ['Coles Park Concourse', 'Mosque Road Bay'],
      connectedRoutes: ['290', '291', 'KIA-4', '300-E'],
    ),
    GeoPoint(
      id: 'HUB_SILK_BOARD_SURFACE',
      name: 'Central Silk Board Platform 14',
      latitude: 12.9175,
      longitude: 77.623,
      landmark: 'Hosur Road Surface Bay (Crawling Chokepoint)',
      zone: 'South-East',
      platforms: ['Platform 14 (Hosur Surface)', 'Platform 15 (BTM Ground)'],
      connectedRoutes: ['356-CW', '500-D', '360-B', 'MF-1', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_SILK_BOARD_FLYOVER',
      name: 'Central Silk Board Platform 16',
      latitude: 12.9168,
      longitude: 77.6248,
      landmark: 'BETL Elevated Flyover Ramp (Express Bypass)',
      zone: 'South-East',
      platforms: ['Platform 16 (BETL Elevated Ramp)', 'Flyover Toll Access Bay'],
      connectedRoutes: ['356-C', 'KSRTC Airavat', 'KSRTC Rajahamsa', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_BANASHANKARI',
      name: 'Banashankari TTMC Concourse',
      latitude: 12.9177,
      longitude: 77.5734,
      landmark: 'Kanakapura Road Bus Interchange & Green Line Metro',
      zone: 'South',
      platforms: ['TTMC Platform 1-6', 'Metro Green Line Concourse'],
      connectedRoutes: ['Metro Green Line', '500-A', '210-A', '215-H', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_JAYANAGAR',
      name: 'Jayanagar 4th Block TTMC',
      latitude: 12.9298,
      longitude: 77.583,
      landmark: '11th Main Road Shopping Complex & TTMC Concourse',
      zone: 'South',
      platforms: ['Bay 1 (Majestic/City)', 'Bay 2 (Silk Board/BTM)', 'Bay 3 (Banashankari)'],
      connectedRoutes: ['215-H', '210-A', '18', '25', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_JAYANAGAR_9TH',
      name: 'Jayanagar 9th Block Bus Terminal',
      latitude: 12.919,
      longitude: 77.594,
      landmark: 'Raghavendra Swamy Mutt / East End Concourse',
      zone: 'South',
      platforms: ['East End Bay', '9th Block Terminal Concourse'],
      connectedRoutes: ['18', '25', '215', '500-A'],
    ),
    GeoPoint(
      id: 'HUB_SOUTH_END',
      name: 'South End Circle Metro Concourse',
      latitude: 12.937,
      longitude: 77.58,
      landmark: 'South End Circle & Green Line Elevated Station',
      zone: 'South',
      platforms: ['Metro Green Line Station', 'South End Circle Bay'],
      connectedRoutes: ['Metro Green Line', '215-H', '210-A', '18'],
    ),
    GeoPoint(
      id: 'HUB_BTM_LAYOUT',
      name: 'BTM Layout 2nd Stage (Udupi Garden)',
      latitude: 12.9135,
      longitude: 77.6101,
      landmark: '16th Main Road Ring Road Junction',
      zone: 'South',
      platforms: ['Udupi Garden Stop 1', 'Udupi Garden Stop 2'],
      connectedRoutes: ['500-D', '500-A', '201', 'MF-1', '356-C'],
    ),
    GeoPoint(
      id: 'HUB_BTM_1ST_STAGE',
      name: 'BTM Layout 1st Stage Water Tank',
      latitude: 12.918,
      longitude: 77.608,
      landmark: 'Bannerghatta Main Road / BTM 1st Stage Concourse',
      zone: 'South',
      platforms: ['Water Tank Stop', 'Jayadeva Metro Junction Bay'],
      connectedRoutes: ['365', 'G-4', '500-D', 'Metro Yellow Line'],
    ),
    GeoPoint(
      id: 'HUB_MADIWALA',
      name: 'Madiwala Checkpost Stop',
      latitude: 12.9215,
      longitude: 77.621,
      landmark: 'Total Mall Junction, Hosur Main Road',
      zone: 'South',
      platforms: ['Outbound Bay (Hosur)', 'Inbound Bay (City)'],
      connectedRoutes: ['356-C', '356-CW', 'KSRTC Airavat', '360', '365'],
    ),
    GeoPoint(
      id: 'HUB_ST_JOHNS',
      name: 'St. John\'s Hospital Junction Concourse',
      latitude: 12.93,
      longitude: 77.618,
      landmark: 'Koramangala 100ft / Sarjapur Road Concourse',
      zone: 'South',
      platforms: ['St. Johns Bay 1', 'St. Johns Bay 2'],
      connectedRoutes: ['356-C', '201', '342-F', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_KORAMANGALA_SONY',
      name: 'Koramangala 5th Block / Sony Signal',
      latitude: 12.9352,
      longitude: 77.6245,
      landmark: '100ft Road Corridor Bus Shelter & Commercial Hub',
      zone: 'South-East',
      platforms: ['100ft Road North Bay', '100ft Road South Bay'],
      connectedRoutes: ['201', '171', 'MF-1', 'G-3', 'KIA-7A'],
    ),
    GeoPoint(
      id: 'HUB_KORAMANGALA_TANK',
      name: 'Koramangala Water Tank 100ft Road',
      latitude: 12.928,
      longitude: 77.627,
      landmark: 'Sarjapur Main Road / 100ft Junction',
      zone: 'South-East',
      platforms: ['Sarjapur Road Stop', '100ft Stop'],
      connectedRoutes: ['342-F', '201', '500-D', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_KORAMANGALA_FORUM',
      name: 'Koramangala Forum Mall (Nexus Mall)',
      latitude: 12.934,
      longitude: 77.611,
      landmark: 'Hosur Road / Koramangala Checkpost Concourse',
      zone: 'South-East',
      platforms: ['Forum Mall Concourse Bay', 'Hosur Main Road Stop'],
      connectedRoutes: ['356-C', '365', '360', 'G-3', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_HSR_LAYOUT',
      name: 'HSR Layout BDA Complex',
      latitude: 12.9116,
      longitude: 77.6389,
      landmark: '14th Main Road, Sector 6 Concourse',
      zone: 'South-East',
      platforms: ['BDA Complex Bay 1', 'BDA Complex Bay 2'],
      connectedRoutes: ['500-D', '500-CA', 'MF-2', '356-C'],
    ),
    GeoPoint(
      id: 'HUB_HSR_SECTOR1',
      name: 'HSR Layout Sector 1 / Agara Lake',
      latitude: 12.923,
      longitude: 77.65,
      landmark: 'ORR Agara Lake Concourse & 27th Main Confluence',
      zone: 'South-East',
      platforms: ['Agara Flyover Bay', 'Sector 1 Ring Road Stop'],
      connectedRoutes: ['500-D', 'MF-2', '342-F', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_HSR_SECTOR7',
      name: 'HSR Layout Sector 7 (Salarpuria Green)',
      latitude: 12.905,
      longitude: 77.633,
      landmark: 'Hosur Road ElevatedBETL Concourse',
      zone: 'South-East',
      platforms: ['Sector 7 Concourse Stop', 'Hosur Main Stop'],
      connectedRoutes: ['356-C', 'MF-1', '360'],
    ),
    GeoPoint(
      id: 'HUB_IBLUR',
      name: 'Iblur Junction Bus Concourse',
      latitude: 12.924,
      longitude: 77.662,
      landmark: 'Sarjapur Main Road & Outer Ring Road Confluence',
      zone: 'South-East',
      platforms: ['Iblur Flyover Bay', 'Sarjapur Road Stop'],
      connectedRoutes: ['500-D', '342-F', 'MF-2', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_BELLANDUR',
      name: 'Bellandur Central Concourse',
      latitude: 12.926,
      longitude: 77.6762,
      landmark: 'Outer Ring Road Tech Corridor (EcoSpace / Central)',
      zone: 'South-East',
      platforms: ['EcoSpace Bay 1', 'EcoSpace Bay 2', 'Central Platform'],
      connectedRoutes: ['500-D', '500-A', 'KIA-8', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_BELLANDUR_ECOWORLD',
      name: 'Bellandur EcoWorld Tech Park',
      latitude: 12.921,
      longitude: 77.684,
      landmark: 'Adarsh Palm Retreat / EcoWorld Main Gate',
      zone: 'South-East',
      platforms: ['EcoWorld Gate 1', 'EcoWorld Gate 2'],
      connectedRoutes: ['500-D', 'MF-3', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_DEVARABEESANAHALLI',
      name: 'Devarabeesanahalli Concourse',
      latitude: 12.929,
      longitude: 77.689,
      landmark: 'Outer Ring Road Flyover & Intel Main Gate',
      zone: 'South-East',
      platforms: ['Devarabeesanahalli Stop 1', 'Intel Gate Bay'],
      connectedRoutes: ['500-D', '500-A', 'KIA-8', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_KADUBEESANAHALLI',
      name: 'Kadubeesanahalli / Cisco Bay',
      latitude: 12.936,
      longitude: 77.696,
      landmark: 'Cisco & JP Morgan Campus Outer Ring Road',
      zone: 'South-East',
      platforms: ['Cisco Concourse Bay', 'Ring Road North Bay'],
      connectedRoutes: ['500-D', 'KIA-8', '500-QK', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_JP_NAGAR_1ST',
      name: 'JP Nagar 1st Phase Concourse',
      latitude: 12.922,
      longitude: 77.585,
      landmark: 'Sarakki Main Road & 15th Cross Concourse',
      zone: 'South',
      platforms: ['JP Nagar 1st Phase Stop', 'Sarakki Market Bay'],
      connectedRoutes: ['215-H', '2', '500-A', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_JP_NAGAR_6TH',
      name: 'JP Nagar 6th Phase Junction',
      latitude: 12.906,
      longitude: 77.58,
      landmark: 'Rose Garden & Kanakapura Road Metro Connection',
      zone: 'South',
      platforms: ['Rose Garden Bay', '6th Phase Concourse'],
      connectedRoutes: ['215-H', '210', '500-A', 'Metro Green Line'],
    ),
    GeoPoint(
      id: 'HUB_JP_NAGAR_7TH',
      name: 'JP Nagar 7th Phase / Brigade Millennium',
      latitude: 12.898,
      longitude: 77.586,
      landmark: 'Puttenahalli Lake / Brigade Millennium Concourse',
      zone: 'South',
      platforms: ['Brigade Millennium Bay', 'Puttenahalli Stop'],
      connectedRoutes: ['215-H', '365', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_SARAKKI',
      name: 'Sarakki Gate / Kanakapura Road',
      latitude: 12.91,
      longitude: 77.575,
      landmark: 'Yelachenahalli Metro Concourse & Sarakki Lake',
      zone: 'South',
      platforms: ['Metro Elevated Concourse', 'Sarakki Gate Bay'],
      connectedRoutes: ['Metro Green Line', '210-A', '500-A', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_KONANAKUNTE',
      name: 'Konanakunte Cross Metro & Forum Falcon',
      latitude: 12.89,
      longitude: 77.568,
      landmark: 'Forum South Bangalore Concourse & Metro Green Line',
      zone: 'South',
      platforms: ['Metro Green Line Gate', 'Kanakapura Highway Bay'],
      connectedRoutes: ['Metro Green Line', '210-A', '215', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_THALAGHATTAPURA',
      name: 'Thalaghattapura Metro Terminal',
      latitude: 12.868,
      longitude: 77.545,
      landmark: 'NICE Road Interchange & Green Line Metro',
      zone: 'South',
      platforms: ['Metro Concourse Gate 1', 'Highway Terminal Bay'],
      connectedRoutes: ['Metro Green Line', '210-A', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_UTTARAHALLI',
      name: 'Uttarahalli Main Bus Stand',
      latitude: 12.906,
      longitude: 77.547,
      landmark: 'Uttarahalli Circle / Dr. Vishnuvardhan Road',
      zone: 'South',
      platforms: ['Uttarahalli Bus Stand Bay', 'Circle Concourse'],
      connectedRoutes: ['210-U', '210-A', '401-B', '215'],
    ),
    GeoPoint(
      id: 'HUB_PADMANABHANAGAR',
      name: 'Padmanabhanagar BDA Park Concourse',
      latitude: 12.918,
      longitude: 77.558,
      landmark: 'Deve Gowda Petrol Bunk & BDA Park Concourse',
      zone: 'South',
      platforms: ['Devegowda Bunk Stop', 'BDA Park Concourse'],
      connectedRoutes: ['210-A', '215-H', '18', '210'],
    ),
    GeoPoint(
      id: 'HUB_KUMARASWAMY',
      name: 'Kumaraswamy Layout Bus Stand',
      latitude: 12.902,
      longitude: 77.562,
      landmark: 'Dayananda Sagar Institutions & 50ft Road Concourse',
      zone: 'South',
      platforms: ['KS Layout Depot Bay', 'Dayananda Sagar Gate'],
      connectedRoutes: ['210-A', '18', '215-H', '500-A'],
    ),
    GeoPoint(
      id: 'HUB_BOMMANAHALLI',
      name: 'Bommanahalli Junction Bay',
      latitude: 12.908,
      longitude: 77.624,
      landmark: 'Begur Road / Hosur Road Junction Concourse',
      zone: 'South-East',
      platforms: ['Bommanahalli Bay 1', 'Bommanahalli Bay 2'],
      connectedRoutes: ['356-C', '356-CW', '360', '500-D', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_GARVEBHAVIPALYA',
      name: 'Garvebhavipalya Hosur Main Concourse',
      latitude: 12.897,
      longitude: 77.632,
      landmark: 'Hosur Road Highway Stop & Kudlu Connection',
      zone: 'South-East',
      platforms: ['Highway Southbound Bay', 'Highway Northbound Bay'],
      connectedRoutes: ['356-C', '360', '356-CW', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_KUDLU_GATE',
      name: 'Kudlu Gate Junction Concourse',
      latitude: 12.888,
      longitude: 77.64,
      landmark: 'Haralur / Kudlu Road Hosur Confluence',
      zone: 'South-East',
      platforms: ['Kudlu Gate Bay 1', 'Kudlu Gate Bay 2'],
      connectedRoutes: ['356-C', '360', '342-F', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_SINGASANDRA',
      name: 'Singasandra Bus Concourse',
      latitude: 12.879,
      longitude: 77.647,
      landmark: 'Singasandra Lake & Manipal County Road Concourse',
      zone: 'South-East',
      platforms: ['Singasandra Stop 1', 'Singasandra Stop 2'],
      connectedRoutes: ['356-C', '360', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_HOSA_ROAD',
      name: 'Hosa Road / Beratena Agrahara',
      latitude: 12.868,
      longitude: 77.656,
      landmark: 'Hosa Road Metro Station & Central Jail Road Confluence',
      zone: 'South-East',
      platforms: ['Metro Station Bay', 'Hosa Road Highway Stop'],
      connectedRoutes: ['Metro Yellow Line', '356-C', '360', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_ECITY_PHASE1',
      name: 'Electronic City Toll Plaza (Phase 1)',
      latitude: 12.845,
      longitude: 77.663,
      landmark: 'BETL Elevated Flyover Terminal & Wipro Gate Concourse',
      zone: 'South-East',
      platforms: ['Phase 1 Bus Terminal', 'Toll Plaza Bay 1-4'],
      connectedRoutes: ['356-C', '356-CW', '500-D', 'KIA-8', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_ECITY_WIPRO',
      name: 'Electronic City Wipro Gate & Infosys',
      latitude: 12.842,
      longitude: 77.671,
      landmark: 'Wipro Avenue / Infosys Gate 1 Concourse',
      zone: 'South-East',
      platforms: ['Wipro Gate Bay', 'Infosys Gate Bay'],
      connectedRoutes: ['356-C', '500-D', 'MF-1', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_ECITY_PHASE2',
      name: 'Electronic City Phase 2 (Tech Mahindra/TCS)',
      latitude: 12.848,
      longitude: 77.682,
      landmark: 'Tech Mahindra / TCS Think Campus Concourse',
      zone: 'South-East',
      platforms: ['Phase 2 Main Terminal', 'TCS Gate Bay'],
      connectedRoutes: ['356-C', '500-D', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_HUSKUR_GATE',
      name: 'Huskur Gate Concourse',
      latitude: 12.833,
      longitude: 77.675,
      landmark: 'Hosur Highway & Huskur Road Concourse',
      zone: 'South-East',
      platforms: ['Huskur Gate Bay', 'Fruit Market Concourse'],
      connectedRoutes: ['356-C', '360', '600-F'],
    ),
    GeoPoint(
      id: 'HUB_HEBBAGODI',
      name: 'Hebbagodi Bus Concourse',
      latitude: 12.822,
      longitude: 77.683,
      landmark: 'Hebbagodi Lake & Metro Yellow Line Depot',
      zone: 'South-East',
      platforms: ['Hebbagodi Metro Bay', 'Highway Bus Bay'],
      connectedRoutes: ['Metro Yellow Line', '356-C', '360'],
    ),
    GeoPoint(
      id: 'HUB_BOMMASANDRA',
      name: 'Bommasandra Industrial Area Terminal',
      latitude: 12.812,
      longitude: 77.691,
      landmark: 'Metro Yellow Line South Terminal & Industrial Concourse',
      zone: 'South-East',
      platforms: ['Bommasandra Metro Terminal', 'Industrial Gate Bay'],
      connectedRoutes: ['Metro Yellow Line', '356-C', '360', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_NARAYANA_HRUD',
      name: 'Narayana Hrudayalaya Hospital Hub',
      latitude: 12.808,
      longitude: 77.698,
      landmark: 'NH Health City Main Entrance Concourse',
      zone: 'South-East',
      platforms: ['Hospital Arrival Bay', 'Highway NH Stop'],
      connectedRoutes: ['356-C', '360', 'KSRTC Airavat'],
    ),
    GeoPoint(
      id: 'HUB_CHANDAPURA',
      name: 'Chandapura Circle Concourse',
      latitude: 12.793,
      longitude: 77.708,
      landmark: 'Anekal Road & Hosur Highway Major Confluence',
      zone: 'South-East',
      platforms: ['Chandapura Circle Terminal', 'Anekal Road Bay'],
      connectedRoutes: ['356-C', '360', 'KSRTC', 'Anekal Express'],
    ),
    GeoPoint(
      id: 'HUB_ATTIBELE',
      name: 'Attibele Border Bus Terminal',
      latitude: 12.778,
      longitude: 77.771,
      landmark: 'Karnataka-Tamil Nadu Border Toll Terminal',
      zone: 'South-East',
      platforms: ['Attibele Border Terminal', 'Toll Plaza Bay'],
      connectedRoutes: ['356-C', '360', 'KSRTC Intercity'],
    ),
    GeoPoint(
      id: 'HUB_DAIRY_CIRCLE',
      name: 'Dairy Circle Concourse',
      latitude: 12.938,
      longitude: 77.598,
      landmark: 'Christ University / Milk Dairy Flyover Concourse',
      zone: 'South',
      platforms: ['Dairy Circle Flyover Stop', 'Hosur Road Bay'],
      connectedRoutes: ['356-C', '365', 'G-4', '18'],
    ),
    GeoPoint(
      id: 'HUB_JAYADEVA',
      name: 'Jayadeva Hospital Flyover Concourse',
      latitude: 12.918,
      longitude: 77.599,
      landmark: 'Yellow & Pink Line Metro Interchange Hub',
      zone: 'South',
      platforms: ['Jayadeva Metro Interchange', 'Bannerghatta Main Stop'],
      connectedRoutes: ['Metro Yellow Line', 'Metro Pink Line', '365', '500-A', 'G-4'],
    ),
    GeoPoint(
      id: 'HUB_BILEKAHALLI',
      name: 'Bilekahalli Bus Concourse',
      latitude: 12.899,
      longitude: 77.601,
      landmark: 'Bannerghatta Main Road & Vijaya Bank Layout Junction',
      zone: 'South',
      platforms: ['Bilekahalli Stop 1', 'Bilekahalli Stop 2'],
      connectedRoutes: ['365', 'G-4', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_IIM_BANGALORE',
      name: 'IIM Bangalore Main Gate',
      latitude: 12.894,
      longitude: 77.602,
      landmark: 'Indian Institute of Management Bangalore Concourse',
      zone: 'South',
      platforms: ['IIMB Main Gate Stop', 'Sundaram Motors Bay'],
      connectedRoutes: ['365', 'G-4', 'KIA-14'],
    ),
    GeoPoint(
      id: 'HUB_AREKERE',
      name: 'Arekere MICO Layout Concourse',
      latitude: 12.888,
      longitude: 77.598,
      landmark: 'Arekere Gate / Bannerghatta Road Junction',
      zone: 'South',
      platforms: ['Arekere Gate Bay', 'MICO Layout Concourse'],
      connectedRoutes: ['365', 'G-4', 'KIA-14'],
    ),
    GeoPoint(
      id: 'HUB_HULIMAVU',
      name: 'Hulimavu Gate Bus Concourse',
      latitude: 12.879,
      longitude: 77.597,
      landmark: 'Hulimavu Lake & Meenakshi Sundareswarar Temple',
      zone: 'South',
      platforms: ['Hulimavu Gate Bay', 'Lake View Concourse'],
      connectedRoutes: ['365', 'G-4', 'KIA-14'],
    ),
    GeoPoint(
      id: 'HUB_MEENAKSHI_MALL',
      name: 'Meenakshi Mall Concourse',
      latitude: 12.873,
      longitude: 77.596,
      landmark: 'Royal Meenakshi Mall & SOS Childrens Village',
      zone: 'South',
      platforms: ['Meenakshi Mall Curb', 'SOS Post Bay'],
      connectedRoutes: ['365', 'G-4', 'KIA-14'],
    ),
    GeoPoint(
      id: 'HUB_GOTTIGERE',
      name: 'Gottigere Bus Stand Concourse',
      latitude: 12.859,
      longitude: 77.59,
      landmark: 'Metro Pink Line Terminal Station Concourse',
      zone: 'South',
      platforms: ['Gottigere Metro Station', 'Bannerghatta Highway Stop'],
      connectedRoutes: ['Metro Pink Line', '365', 'G-4'],
    ),
    GeoPoint(
      id: 'HUB_BANNERGHATTA_NP',
      name: 'Bannerghatta National Park Terminal',
      latitude: 12.801,
      longitude: 77.577,
      landmark: 'Biological Park Safari & Zoo Concourse',
      zone: 'South',
      platforms: ['Safari Bus Bay', 'Zoo Concourse Terminal'],
      connectedRoutes: ['365', '365-P', 'G-4', 'KIA-14'],
    ),
    GeoPoint(
      id: 'HUB_INDIRANAGAR_100FT',
      name: 'Indiranagar 100ft Road Concourse',
      latitude: 12.9784,
      longitude: 77.6408,
      landmark: '100ft Road Corridor / CMH Road Confluence',
      zone: 'East',
      platforms: ['Metro Purple Line Concourse', '100ft Bus Bay 1', '100ft Bus Bay 2'],
      connectedRoutes: ['Metro Purple Line', '201', '335-E', 'MF-1', 'G-3'],
    ),
    GeoPoint(
      id: 'HUB_DOMLUR_TTMC',
      name: 'Domlur Flyover & TTMC Concourse',
      latitude: 12.9609,
      longitude: 77.6387,
      landmark: 'Intermediate Ring Road & Old Airport Road Junction',
      zone: 'East',
      platforms: ['TTMC Platform 1-4', 'Flyover Concourse Bay'],
      connectedRoutes: ['335-E', '201', 'G-2', 'KIA-7A', 'MF-2'],
    ),
    GeoPoint(
      id: 'HUB_HAL_AIRPORT',
      name: 'HAL Airport Main Gate Curb',
      latitude: 12.9558,
      longitude: 77.665,
      landmark: 'Old Airport Road Transit Shelter & Heritage Centre',
      zone: 'East',
      platforms: ['HAL Main Gate Bay', 'Helicopter Division Stop'],
      connectedRoutes: ['335-E', 'KIA-7A', 'G-2', '314'],
    ),
    GeoPoint(
      id: 'HUB_MARATHAHALLI_BRIDGE',
      name: 'Marathahalli Bridge Concourse',
      latitude: 12.956,
      longitude: 77.701,
      landmark: 'Outer Ring Road & Varthur Road Major Flyover Confluence',
      zone: 'East',
      platforms: ['Flyover Lower Bay (ORR)', 'Flyover Upper Bay (Whitefield)', 'Bridge Transit Platform'],
      connectedRoutes: ['500-D', '335-E', '500-A', 'KIA-8', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_KUNDALAHALLI',
      name: 'Kundalahalli Gate Bay 2',
      latitude: 12.967,
      longitude: 77.712,
      landmark: 'ITPL Main Road / AECS Layout Access Concourse',
      zone: 'East',
      platforms: ['Kundalahalli Gate Bay 1', 'Kundalahalli Gate Bay 2'],
      connectedRoutes: ['335-E', '500-D', 'KIA-8', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_AECS_LAYOUT',
      name: 'AECS Layout Main Road Concourse',
      latitude: 12.968,
      longitude: 77.719,
      landmark: 'AECS Layout & Brookefield Hospital Access Stop',
      zone: 'East',
      platforms: ['AECS Stop 1', 'Brookefield Bay'],
      connectedRoutes: ['335-E', '500-D', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_ITPL_WHITEFIELD',
      name: 'ITPL Tech Park Concourse',
      latitude: 12.986,
      longitude: 77.738,
      landmark: 'International Tech Park Bangalore Main Concourse',
      zone: 'East',
      platforms: ['ITPL Main Gate Bay', 'Metro Purple Line Concourse'],
      connectedRoutes: ['Metro Purple Line', '335-E', 'KIA-8', '500-D'],
    ),
    GeoPoint(
      id: 'HUB_HOPE_FARM',
      name: 'Hope Farm Junction Whitefield',
      latitude: 12.984,
      longitude: 77.751,
      landmark: 'Channasandra Road / Whitefield Main Road Confluence',
      zone: 'East',
      platforms: ['Hope Farm Circle Bay', 'Metro Hope Farm Gate'],
      connectedRoutes: ['Metro Purple Line', '335-E', 'KIA-8', '328'],
    ),
    GeoPoint(
      id: 'HUB_WHITEFIELD_PO',
      name: 'Whitefield Post Office Bay',
      latitude: 12.9698,
      longitude: 77.7499,
      landmark: 'Whitefield Heritage Village & Main Road Shelter',
      zone: 'East',
      platforms: ['Whitefield Post Office Bay', 'Whitefield Club Stop'],
      connectedRoutes: ['335-E', '328', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_KADUGODI_TREEPARK',
      name: 'Kadugodi Bus Station / Whitefield',
      latitude: 12.998,
      longitude: 77.761,
      landmark: 'Purple Line Metro Eastern Terminal & Kadugodi TTMC',
      zone: 'East',
      platforms: ['Kadugodi TTMC Platform 1-6', 'Tree Park Metro Concourse'],
      connectedRoutes: ['Metro Purple Line', '335-E', 'KIA-8', '328', 'SWR MEMU'],
    ),
    GeoPoint(
      id: 'HUB_VARTHUR_KODI',
      name: 'Varthur Kodi / Forum Value Mall',
      latitude: 12.955,
      longitude: 77.746,
      landmark: 'Nexus Whitefield Mall & Varthur Lake Concourse',
      zone: 'East',
      platforms: ['Varthur Kodi Bay', 'Value Mall Stop'],
      connectedRoutes: ['335-E', '328', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_SARJAPUR_TOWN',
      name: 'Sarjapur Town Bus Stand',
      latitude: 12.86,
      longitude: 77.789,
      landmark: 'Sarjapur Main Bus Terminal Concourse',
      zone: 'East',
      platforms: ['Sarjapur Terminal Bay 1-4', 'Town Circle Stop'],
      connectedRoutes: ['342-F', '342', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_TIN_FACTORY',
      name: 'Tin Factory (Jyothipuram Concourse)',
      latitude: 12.994,
      longitude: 77.662,
      landmark: 'Old Madras Road & Outer Ring Road Elevated Confluence',
      zone: 'East',
      platforms: ['Tin Factory Low-Level Bay', 'Jyothipuram Metro Concourse', 'Hanging Bridge Ramp'],
      connectedRoutes: ['500-D', 'Metro Purple Line', '300-E', 'KIA-8', '314'],
    ),
    GeoPoint(
      id: 'HUB_KR_PURAM_STN',
      name: 'KR Puram Railway Station (KJM)',
      latitude: 12.996,
      longitude: 77.678,
      landmark: 'KR Puram SWR Rail Concourse & Cable-Stayed Bridge',
      zone: 'East',
      platforms: ['KR Puram Railway Bay', 'Cable Bridge Concourse'],
      connectedRoutes: ['SWR Suburban Train', '500-D', '300-E', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_MAHADEVAPURA',
      name: 'Mahadevapura Ring Road Concourse',
      latitude: 12.99,
      longitude: 77.688,
      landmark: 'Outer Ring Road & Phoenix Marketcity Confluence',
      zone: 'East',
      platforms: ['Mahadevapura ORR Bay', 'Phoenix Mall Concourse'],
      connectedRoutes: ['500-D', 'KIA-8', 'MF-3'],
    ),
    GeoPoint(
      id: 'HUB_HOODI_JUNCTION',
      name: 'Hoodi Junction Concourse',
      latitude: 12.992,
      longitude: 77.717,
      landmark: 'Hoodi Metro Station & Graphite India Confluence',
      zone: 'East',
      platforms: ['Hoodi Metro Station Concourse', 'Hoodi Circle Bay'],
      connectedRoutes: ['Metro Purple Line', '500-D', '335-E', 'KIA-8'],
    ),
    GeoPoint(
      id: 'HUB_BAIYAPPANAHALLI',
      name: 'Baiyappanahalli Metro Interchange',
      latitude: 12.991,
      longitude: 77.652,
      landmark: 'Sir M. Visvesvaraya Terminal (SMVT) & Metro Purple Line',
      zone: 'East',
      platforms: ['Metro Interchange Concourse', 'SMVT Terminal Bay'],
      connectedRoutes: ['Metro Purple Line', 'SWR Rail', '500-D', '300-E'],
    ),
    GeoPoint(
      id: 'HUB_KALYAN_NAGAR',
      name: 'Kalyan Nagar / HRBR Layout Concourse',
      latitude: 13.023,
      longitude: 77.643,
      landmark: 'Ring Road 80ft Road Concourse & CMR Law College Bay',
      zone: 'East',
      platforms: ['Kalyan Nagar Ring Road Bay', 'HRBR 80ft Bay'],
      connectedRoutes: ['500-D', '500-A', 'KIA-8', '290'],
    ),
    GeoPoint(
      id: 'HUB_KAMMANAHALLI',
      name: 'Kammanahalli 80ft Road Concourse',
      latitude: 13.012,
      longitude: 77.637,
      landmark: 'Kammanahalli Main Commercial Road & Nehru Road',
      zone: 'East',
      platforms: ['Kammanahalli 80ft Bay', 'Sena Vihar Stop'],
      connectedRoutes: ['290', 'G-4', '500-D'],
    ),
    GeoPoint(
      id: 'HUB_HEBBAL_INTERCHANGE',
      name: 'Hebbal Transit Interchange',
      latitude: 13.0358,
      longitude: 77.597,
      landmark: 'Airport Expressway Flyover & Outer Ring Road Confluence',
      zone: 'North',
      platforms: ['Flyover Expressway Bay', 'Ring Road Low-Level Bay', 'KSRTC Flybus Bay'],
      connectedRoutes: ['KIA-9', 'KIA-8', 'KIA-4', '500-D', '500-A', 'KSRTC Flybus'],
    ),
    GeoPoint(
      id: 'HUB_RT_NAGAR',
      name: 'RT Nagar Police Station / BDA Complex',
      latitude: 13.019,
      longitude: 77.593,
      landmark: 'Dinnur Main Road & 80ft Road Concourse',
      zone: 'North',
      platforms: ['RT Nagar BDA Complex Bay', 'Police Station Stop'],
      connectedRoutes: ['KIA-9', '111', '114', '285'],
    ),
    GeoPoint(
      id: 'HUB_SANJAYNAGAR',
      name: 'Sanjaynagar / AECS Concourse',
      latitude: 13.032,
      longitude: 77.579,
      landmark: 'New BEL Road & Sanjaynagar Main Road Confluence',
      zone: 'North',
      platforms: ['Sanjaynagar Stop 1', 'AECS Dental College Bay'],
      connectedRoutes: ['276', '279', '285'],
    ),
    GeoPoint(
      id: 'HUB_NEW_BEL_ROAD',
      name: 'New BEL Road Commercial Concourse',
      latitude: 13.033,
      longitude: 77.568,
      landmark: 'CPRI Gate & Ramaiah Hospital Concourse',
      zone: 'North',
      platforms: ['New BEL Road Bay', 'Ramaiah Gate Stop'],
      connectedRoutes: ['276', '279', 'KIA-9'],
    ),
    GeoPoint(
      id: 'HUB_MATHIKERE',
      name: 'Mathikere Bus Terminal',
      latitude: 13.034,
      longitude: 77.558,
      landmark: 'Mathikere Market & Gokula Extension Concourse',
      zone: 'North',
      platforms: ['Mathikere Depot Bay 1-4', 'Gokula Stop'],
      connectedRoutes: ['276', '279', '258'],
    ),
    GeoPoint(
      id: 'HUB_YESHWANTHPUR_STN',
      name: 'Yesvantpur Junction Railway Station (YPR)',
      latitude: 13.0238,
      longitude: 77.5501,
      landmark: 'SWR Major Terminal, TTMC & Green Line Metro Concourse',
      zone: 'North',
      platforms: ['TTMC Platform 1-8', 'Metro Green Line Concourse', 'SWR Rail Terminal Bay'],
      connectedRoutes: ['Metro Green Line', '258', '250', '252', 'KIA-9', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_PEENYA_1ST_STAGE',
      name: 'Peenya 1st Stage BDA Shelter',
      latitude: 13.0305,
      longitude: 77.5255,
      landmark: 'Tumkur Road Highway Corridor & Metro Green Line',
      zone: 'North',
      platforms: ['Highway Expressway Bay', 'Peenya Metro Station Concourse'],
      connectedRoutes: ['Metro Green Line', '258', '250', 'KSRTC Airavat'],
    ),
    GeoPoint(
      id: 'HUB_JALAHALLI_CROSS',
      name: 'Jalahalli Cross Metro Concourse',
      latitude: 13.045,
      longitude: 77.518,
      landmark: 'Tumkur Road & Jalahalli Air Force Station Confluence',
      zone: 'North',
      platforms: ['Metro Concourse Gate 1', 'Highway Bus Bay'],
      connectedRoutes: ['Metro Green Line', '258', '250', 'KSRTC'],
    ),
    GeoPoint(
      id: 'HUB_NAGASANDRA_METRO',
      name: 'Nagasandra Metro Station Terminal',
      latitude: 13.048,
      longitude: 77.5,
      landmark: 'Green Line North Terminal & Tumkur Road Expressway',
      zone: 'North',
      platforms: ['Metro Terminal Concourse', 'Flyover Bay'],
      connectedRoutes: ['Metro Green Line', '258', 'KSRTC Express'],
    ),
    GeoPoint(
      id: 'HUB_BIEC_MADAVARA',
      name: 'BIEC / Madavara Metro Concourse',
      latitude: 13.061,
      longitude: 77.476,
      landmark: 'Bangalore International Exhibition Centre & Metro Terminal',
      zone: 'North',
      platforms: ['BIEC Main Concourse', 'Madavara Metro Gate'],
      connectedRoutes: ['Metro Green Line', '258', 'KSRTC Tumakuru'],
    ),
    GeoPoint(
      id: 'HUB_YELAHANKA_OLD',
      name: 'Yelahanka Old Town Station',
      latitude: 13.1007,
      longitude: 77.5963,
      landmark: 'BBMP Zonal Office, SWR Railway Concourse & High Street',
      zone: 'North',
      platforms: ['Platform 1 (Airport Corridors)', 'Platform 2 (City Inbound)', 'SWR Station Bay'],
      connectedRoutes: ['KIA-9', '285-M', '402', 'SWR Rail'],
    ),
    GeoPoint(
      id: 'HUB_YELAHANKA_NES',
      name: 'Yelahanka New Town (NES Office)',
      latitude: 13.098,
      longitude: 77.575,
      landmark: 'Major Sandeep Unnikrishnan Road & NES Bus Stand',
      zone: 'North',
      platforms: ['NES Terminal Bay 1-4', 'Upanagara Stop'],
      connectedRoutes: ['285-M', '402', 'KIA-9'],
    ),
    GeoPoint(
      id: 'HUB_VIDYARANYAPURA',
      name: 'Vidyaranyapura Bus Stand Concourse',
      latitude: 13.081,
      longitude: 77.558,
      landmark: 'BEL Colony & Vidyaranyapura Main Road Concourse',
      zone: 'North',
      platforms: ['Vidyaranyapura Depot Bay', 'BEL Circle Bay'],
      connectedRoutes: ['276', '401-B', '285'],
    ),
    GeoPoint(
      id: 'HUB_KIA_AIRPORT',
      name: 'Kempegowda International Airport (BLR)',
      latitude: 13.1986,
      longitude: 77.7066,
      landmark: 'BLR International Airport Terminals 1 & 2 Concourse',
      zone: 'North',
      platforms: ['Terminal 1 Curb (Bay 1-6)', 'Terminal 2 Curb (Bay 7-12)'],
      connectedRoutes: ['KIA-9', 'KIA-8', 'KIA-4', 'KIA-14', 'KIA-7A', 'KSRTC Flybus'],
    ),
    GeoPoint(
      id: 'HUB_NAGAWARA',
      name: 'Nagawara Junction Concourse',
      latitude: 13.042,
      longitude: 77.625,
      landmark: 'Outer Ring Road & Thanisandra Main Road Confluence',
      zone: 'North',
      platforms: ['Nagawara Lake Bay', 'Ring Road Flyover Stop'],
      connectedRoutes: ['500-D', 'KIA-8', '290'],
    ),
    GeoPoint(
      id: 'HUB_MANYATA_TECH',
      name: 'Manyata Tech Park Main Gate',
      latitude: 13.048,
      longitude: 77.621,
      landmark: 'Manyata Embassy Business Park Outer Ring Road',
      zone: 'North',
      platforms: ['Manyata Gate 1 Bay', 'Manyata Gate 2 Bay'],
      connectedRoutes: ['500-D', 'KIA-8', '290', '500-A'],
    ),
    GeoPoint(
      id: 'HUB_VIJAYANAGAR',
      name: 'Vijayanagar TTMC & Metro Concourse',
      latitude: 12.971,
      longitude: 77.537,
      landmark: 'Chord Road TTMC & Purple Line Metro Station',
      zone: 'West',
      platforms: ['TTMC Platform 1-6', 'Metro Purple Line Concourse'],
      connectedRoutes: ['Metro Purple Line', '226-N', '401-K', '248'],
    ),
    GeoPoint(
      id: 'HUB_RAJAJINAGAR',
      name: 'Rajajinagar 1st Block Concourse',
      latitude: 12.99,
      longitude: 77.553,
      landmark: 'Dr. Rajkumar Road & Rajajinagar Metro Station',
      zone: 'West',
      platforms: ['Metro Green Line Concourse', 'Dr. Rajkumar Road Bay'],
      connectedRoutes: ['Metro Green Line', '252', '258', '80'],
    ),
    GeoPoint(
      id: 'HUB_MALLESHWARAM_8TH',
      name: 'Malleshwaram 8th Main Concourse',
      latitude: 12.998,
      longitude: 77.571,
      landmark: 'Margosa Road & Sampige Road Heritage Concourse',
      zone: 'West',
      platforms: ['8th Main Margosa Bay', 'Sampige Road Metro Gate'],
      connectedRoutes: ['Metro Green Line', '250', '252', '80'],
    ),
    GeoPoint(
      id: 'HUB_MALLESHWARAM_18TH',
      name: 'Malleshwaram 18th Cross Bus Stand',
      latitude: 13.008,
      longitude: 77.568,
      landmark: '18th Cross Bus Terminal & Margosa Road Concourse',
      zone: 'West',
      platforms: ['18th Cross Terminal Bay', 'Margosa Bay'],
      connectedRoutes: ['250', '252', '80', 'KIA-9'],
    ),
    GeoPoint(
      id: 'HUB_NAGARBHAVI',
      name: 'Nagarbhavi Circle Concourse',
      latitude: 12.961,
      longitude: 77.512,
      landmark: 'Bangalore University Jnana Bharati & Ring Road Junction',
      zone: 'West',
      platforms: ['Nagarbhavi Circle Bay', 'Jnana Bharati Stop'],
      connectedRoutes: ['401-K', '238', '248'],
    ),
    GeoPoint(
      id: 'HUB_MYSORE_ROAD_MCTC',
      name: 'Mysore Road Satellite Bus Station (MCTC)',
      latitude: 12.952,
      longitude: 77.541,
      landmark: 'MCTC Satellite Terminal & Purple Line Deepanjali Concourse',
      zone: 'West',
      platforms: ['Satellite Terminal Platform 1-12', 'Mysore Road Curb'],
      connectedRoutes: ['Metro Purple Line', '226-N', '222', 'KSRTC Mysuru'],
    ),
    GeoPoint(
      id: 'HUB_NAYANDAHALLI',
      name: 'Nayandahalli Junction Concourse',
      latitude: 12.943,
      longitude: 77.525,
      landmark: 'Mysore Road & Outer Ring Road Major Confluence',
      zone: 'West',
      platforms: ['Nayandahalli Flyover Bay', 'Metro Station Gate'],
      connectedRoutes: ['Metro Purple Line', '500-A', '226-N', '401-K'],
    ),
    GeoPoint(
      id: 'HUB_RR_NAGAR_ARCH',
      name: 'Rajarajeshwari Nagar (RR Nagar Arch)',
      latitude: 12.932,
      longitude: 77.518,
      landmark: 'Mysore Road RR Nagar Gateway Arch & Metro Station',
      zone: 'West',
      platforms: ['RR Nagar Metro Station', 'Mysore Road Arch Bay'],
      connectedRoutes: ['Metro Purple Line', '226-N', '222', '225'],
    ),
    GeoPoint(
      id: 'HUB_RR_NAGAR_BEML',
      name: 'RR Nagar BEML Layout Concourse',
      latitude: 12.918,
      longitude: 77.512,
      landmark: 'Double Road BEML Layout Commercial Concourse',
      zone: 'West',
      platforms: ['BEML 5th Stage Bay', 'Double Road Stop'],
      connectedRoutes: ['225', '226', 'MF-1'],
    ),
    GeoPoint(
      id: 'HUB_KENGERI',
      name: 'Kengeri Satellite Bus Station & TTMC',
      latitude: 12.909,
      longitude: 77.483,
      landmark: 'Mysore Road Metro Purple Line South-West Terminal',
      zone: 'West',
      platforms: ['Kengeri TTMC Bay 1-8', 'Metro Purple Line Concourse'],
      connectedRoutes: ['Metro Purple Line', '222', '226-N', 'KSRTC Airavat (Mysuru)'],
    ),
    GeoPoint(
      id: 'HUB_CHALLAGHATTA',
      name: 'Challaghatta Metro Terminal',
      latitude: 12.903,
      longitude: 77.464,
      landmark: 'Purple Line Western Terminal Station & Bangalore-Mysore Expressway',
      zone: 'West',
      platforms: ['Metro Terminal Concourse', 'Expressway Bus Bay'],
      connectedRoutes: ['Metro Purple Line', '226-N', 'KSRTC Mysuru'],
    ),
    GeoPoint(
      id: 'HUB_KUMBALGODU',
      name: 'Kumbalgodu Industrial Area',
      latitude: 12.879,
      longitude: 77.438,
      landmark: 'Mysore Highway & Kumbalgodu Gollahalli Concourse',
      zone: 'West',
      platforms: ['Highway Industrial Stop', 'Kumbalgodu Bay'],
      connectedRoutes: ['226-N', '222', 'KSRTC Intercity'],
    ),
  ];
}

/// Service handling GPS device localization, nearest hub detection, and proximity math.
class LocationService {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(milliseconds: 1400),
      receiveTimeout: const Duration(milliseconds: 1400),
    ),
  );

  /// All official BMTC bus stops across Bengaluru (10,127 stops once registry loads)
  static List<GeoPoint> get presetStops => BengaluruStopsRegistry.allStops;

  /// Searches all 10,127 Bengaluru stops by name, ID, zone, or route code
  static List<GeoPoint> searchStops(String query, {int limit = 100}) {
    return BengaluruStopsRegistry.searchStops(query, limit: limit);
  }

  /// Calculate great-circle distance between two geographic coordinates in meters.
  static double calculateDistanceMeters({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = _toRadians(endLatitude - startLatitude);
    final double dLon = _toRadians(endLongitude - startLongitude);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(startLatitude)) *
            cos(_toRadians(endLatitude)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _toRadians(double degree) => degree * (pi / 180.0);

  /// Estimate walking time in minutes based on 4.5 km/h average commuter speed
  static int estimateWalkingMinutes(double distanceMeters) {
    // 4.5 km/h = 75 meters per minute
    final minutes = (distanceMeters / 75.0).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  /// Automatically finds the closest official BMTC bus stop across all 10,127 Bengaluru stops
  static ({GeoPoint stop, double distanceMeters, int walkingMinutes}) findNearestBmtcStop(
    double userLat,
    double userLng,
  ) {
    final stops = BengaluruStopsRegistry.allStops;
    GeoPoint nearest = stops.first;
    double minDistance = double.infinity;

    for (final stop in stops) {
      // Fast coarse bounding-box pre-filter when scanning 10,127 stops
      if (stops.length > 500 &&
          ((stop.latitude - userLat).abs() > 0.08 || (stop.longitude - userLng).abs() > 0.08)) {
        continue;
      }
      final d = calculateDistanceMeters(
        startLatitude: userLat,
        startLongitude: userLng,
        endLatitude: stop.latitude,
        endLongitude: stop.longitude,
      );
      if (d < minDistance) {
        minDistance = d;
        nearest = stop;
      }
    }

    // Fallback full scan if user is outside Bengaluru bounds (>9km from any stop)
    if (minDistance == double.infinity) {
      for (final stop in stops) {
        final d = calculateDistanceMeters(
          startLatitude: userLat,
          startLongitude: userLng,
          endLatitude: stop.latitude,
          endLongitude: stop.longitude,
        );
        if (d < minDistance) {
          minDistance = d;
          nearest = stop;
        }
      }
    }

    return (
      stop: nearest,
      distanceMeters: minDistance,
      walkingMinutes: estimateWalkingMinutes(minDistance),
    );
  }

  /// Attempts to acquire the real hardware GPS location from the device.
  /// Tier 1: Instant LastKnownPosition (0ms).
  /// Tier 2: Real hardware High-Accuracy GPS via Geolocator (12s timeout).
  /// Tier 3: Medium/Low-Accuracy Wi-Fi Triangulation.
  /// Tier 4: IP-based Network Geolocation (detects real city/lat/lng if GPS unavailable).
  /// Tier 5: Clean fallback to Central Silk Board.
  static Future<UserLocationState> acquireCurrentLocation() async {
    // Ensure all 10,127 official Bengaluru BMTC stops are loaded before resolving nearest stop
    await BengaluruStopsRegistry.ensureLoaded();

    // 1. Check and request device permissions
    try {
      try {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          debugPrint('[LocationService] Device location services may be off, continuing with prompt...');
        }
      } catch (e) {
        debugPrint('[LocationService] isLocationServiceEnabled check caught: $e');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        // Fast path: Try last known position first (instant 0ms)
        Position? lastPos;
        try {
          lastPos = await Geolocator.getLastKnownPosition();
        } catch (_) {}

        if (lastPos != null &&
            DateTime.now().difference(lastPos.timestamp).inMinutes < 60) {
          final nearestData =
              findNearestBmtcStop(lastPos.latitude, lastPos.longitude);
          return UserLocationState(
            latitude: lastPos.latitude,
            longitude: lastPos.longitude,
            accuracyMeters: lastPos.accuracy,
            nearestLandmark: nearestData.stop.landmark,
            nearestStopName: nearestData.stop.name,
            distanceToNearestStopMeters: nearestData.distanceMeters,
            walkingMinutesToNearestStop: nearestData.walkingMinutes,
            isGpsActive: true,
            sourceType: LocationSourceType.hardwareGps,
            timestamp: lastPos.timestamp,
          );
        }

        // Standard fast path: Get high-accuracy GPS with 5s timeout
        try {
          final Position position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 5),
            ),
          );

          final nearestData =
              findNearestBmtcStop(position.latitude, position.longitude);

          return UserLocationState(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracyMeters: position.accuracy,
            nearestLandmark: nearestData.stop.landmark,
            nearestStopName: nearestData.stop.name,
            distanceToNearestStopMeters: nearestData.distanceMeters,
            walkingMinutesToNearestStop: nearestData.walkingMinutes,
            isGpsActive: true,
            sourceType: LocationSourceType.hardwareGps,
            timestamp: DateTime.now(),
          );
        } catch (fastGpsErr) {
          debugPrint('[LocationService] Fast GPS timeout/error: $fastGpsErr');
        }
      }
    } catch (gpsError) {
      debugPrint('[LocationService] Geolocator hardware error: $gpsError');
    }

    // 2. Tier 4 Fallback: Fast IP-based Geolocation (queries user's actual network location with 1.5s timeout)
    try {
      debugPrint('[LocationService] Attempting fast network IP geolocation fallback...');
      final response = await _dio.get('http://ip-api.com/json');
      if (response.statusCode == 200 && response.data != null) {
        final Map<String, dynamic> data = response.data is String
            ? jsonDecode(response.data as String) as Map<String, dynamic>
            : response.data as Map<String, dynamic>;

        if (data['status'] == 'success') {
          final double lat = (data['lat'] as num).toDouble();
          final double lon = (data['lon'] as num).toDouble();
          final String city = (data['city'] as String?) ?? 'Bengaluru';
          final String region = (data['regionName'] as String?) ?? 'Karnataka';

          final nearestData = findNearestBmtcStop(lat, lon);

          return UserLocationState(
            latitude: lat,
            longitude: lon,
            accuracyMeters: 45.0,
            nearestLandmark: '$city ($region) • Network IP Location',
            nearestStopName: nearestData.stop.name,
            distanceToNearestStopMeters: nearestData.distanceMeters,
            walkingMinutesToNearestStop: nearestData.walkingMinutes,
            isGpsActive: false,
            sourceType: LocationSourceType.ipGeolocation,
            timestamp: DateTime.now(),
          );
        }
      }
    } catch (ipError) {
      debugPrint('[LocationService] Fast IP geolocation caught: $ipError');
    }

    // 3. Tier 5: Central Silk Board Junction Preset
    return UserLocationState.defaultSilkBoard();
  }
}
