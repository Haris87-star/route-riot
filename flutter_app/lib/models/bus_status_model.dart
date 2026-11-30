import 'dart:math';

/// Represents the real-time operational status and crowding telemetry of a transit bus.
class BusStatusModel {
  final String busId;
  final String? licensePlate;
  final String modelName;
  final String? routeCode;
  final String? routeName;
  final int capacity;
  final int passengerCount;
  final double occupancyPercentage;
  final String occupancyStatus;
  final bool isOvercrowded;
  final String source;
  final String busOperationalStatus;
  final DateTime lastUpdated;
  final bool isDemoData;

  // Real-time GPS & Movement Telemetry
  final double? latitude;
  final double? longitude;
  final double? speedKmH;
  final double? headingDegrees;
  final String? nextStopName;
  final int? etaMinutes;

  // Dual Prediction Intelligence (100% Real Live YOLO26n + Real BMTC XGBoost ML)
  final bool hasLiveDetection;
  final bool hasLivePrediction;
  final int? yoloHeadcount;
  final String yoloModelLabel;
  final double? aiPredictedOccupancy;
  final String aiPredictedSurgeStatus;
  final String aiModelLabel;

  const BusStatusModel({
    required this.busId,
    this.licensePlate,
    required this.modelName,
    this.routeCode,
    this.routeName,
    required this.capacity,
    required this.passengerCount,
    required this.occupancyPercentage,
    required this.occupancyStatus,
    required this.isOvercrowded,
    required this.source,
    required this.busOperationalStatus,
    required this.lastUpdated,
    this.isDemoData = false,
    this.latitude,
    this.longitude,
    this.speedKmH,
    this.headingDegrees,
    this.nextStopName,
    this.etaMinutes,
    this.hasLiveDetection = false,
    this.hasLivePrediction = false,
    this.yoloHeadcount,
    this.yoloModelLabel = 'Awaiting Live Bus Camera',
    this.aiPredictedOccupancy,
    this.aiPredictedSurgeStatus = 'NO_LIVE_FORECAST',
    this.aiModelLabel = 'RouteRiot-BMTC-XGBOOST-v1.1',
  });

  /// True if telemetry hasn't been refreshed for more than 5 minutes
  bool get isStale {
    final diff = DateTime.now().toUtc().difference(lastUpdated.toUtc());
    return diff.inMinutes >= 5;
  }

  /// Calculates distance in meters from a user's location
  double? distanceFromUserMeters(double userLat, double userLng) {
    if (latitude == null || longitude == null) return null;
    const double earthRadiusMeters = 6371000.0;
    final double dLat = (latitude! - userLat) * (pi / 180.0);
    final double dLon = (longitude! - userLng) * (pi / 180.0);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(userLat * (pi / 180.0)) *
            cos(latitude! * (pi / 180.0)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// Formatted distance string e.g. "240 m" or "1.4 km"
  String formattedDistance(double userLat, double userLng) {
    final d = distanceFromUserMeters(userLat, userLng);
    if (d == null) return '--';
    if (d < 1000) {
      return '${d.round()} m';
    }
    return '${(d / 1000).toStringAsFixed(1)} km';
  }

  factory BusStatusModel.fromJson(Map<String, dynamic> json, {bool isDemo = false}) {
    DateTime parsedDate;
    try {
      parsedDate = json['last_updated'] != null
          ? DateTime.parse(json['last_updated'] as String)
          : DateTime.now().toUtc();
    } catch (_) {
      parsedDate = DateTime.now().toUtc();
    }

    final src = (json['source'] as String? ?? 'AWAITING_CAMERA').toUpperCase();
    final isLive = src.contains('YOLO') || src.contains('CAMERA') || src.contains('SENSOR') || src.contains('LIVE');

    return BusStatusModel(
      busId: json['bus_id'] as String? ?? 'UNKNOWN',
      licensePlate: json['license_plate'] as String?,
      modelName: json['model_name'] as String? ?? 'BMTC Transit Bus',
      routeCode: json['route_code'] as String?,
      routeName: json['route_name'] as String?,
      capacity: (json['capacity'] as num?)?.toInt() ?? 50,
      passengerCount: (json['passenger_count'] as num?)?.toInt() ?? 0,
      occupancyPercentage: (json['occupancy_percentage'] as num?)?.toDouble() ?? 0.0,
      occupancyStatus: (json['occupancy_status'] as String?)?.toUpperCase() ?? 'NO_LIVE_DATA',
      isOvercrowded: json['is_overcrowded'] as bool? ?? false,
      source: src,
      busOperationalStatus: json['bus_operational_status'] as String? ?? 'ACTIVE',
      lastUpdated: parsedDate,
      isDemoData: isDemo,
      hasLiveDetection: isLive,
      hasLivePrediction: json['predicted_occupancy_percentage'] != null,
      yoloHeadcount: isLive ? (json['passenger_count'] as num?)?.toInt() : null,
      yoloModelLabel: isLive ? src : 'Awaiting Live Bus Camera',
      aiPredictedOccupancy: (json['predicted_occupancy_percentage'] as num?)?.toDouble(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      speedKmH: (json['speed_kmh'] as num?)?.toDouble(),
      headingDegrees: (json['heading_deg'] as num?)?.toDouble(),
      nextStopName: json['next_stop_name'] as String?,
      etaMinutes: (json['eta_minutes'] as num?)?.toInt(),
    );
  }

  BusStatusModel copyWith({
    String? busId,
    String? licensePlate,
    String? modelName,
    String? routeCode,
    String? routeName,
    int? capacity,
    int? passengerCount,
    double? occupancyPercentage,
    String? occupancyStatus,
    bool? isOvercrowded,
    String? source,
    String? busOperationalStatus,
    DateTime? lastUpdated,
    bool? isDemoData,
    bool? hasLiveDetection,
    bool? hasLivePrediction,
    double? latitude,
    double? longitude,
    double? speedKmH,
    double? headingDegrees,
    String? nextStopName,
    int? etaMinutes,
    int? yoloHeadcount,
    String? yoloModelLabel,
    double? aiPredictedOccupancy,
    String? aiPredictedSurgeStatus,
    String? aiModelLabel,
  }) {
    return BusStatusModel(
      busId: busId ?? this.busId,
      licensePlate: licensePlate ?? this.licensePlate,
      modelName: modelName ?? this.modelName,
      routeCode: routeCode ?? this.routeCode,
      routeName: routeName ?? this.routeName,
      capacity: capacity ?? this.capacity,
      passengerCount: passengerCount ?? this.passengerCount,
      occupancyPercentage: occupancyPercentage ?? this.occupancyPercentage,
      occupancyStatus: occupancyStatus ?? this.occupancyStatus,
      isOvercrowded: isOvercrowded ?? this.isOvercrowded,
      source: source ?? this.source,
      busOperationalStatus: busOperationalStatus ?? this.busOperationalStatus,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      isDemoData: isDemoData ?? this.isDemoData,
      hasLiveDetection: hasLiveDetection ?? this.hasLiveDetection,
      hasLivePrediction: hasLivePrediction ?? this.hasLivePrediction,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speedKmH: speedKmH ?? this.speedKmH,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      nextStopName: nextStopName ?? this.nextStopName,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      yoloHeadcount: yoloHeadcount ?? this.yoloHeadcount,
      yoloModelLabel: yoloModelLabel ?? this.yoloModelLabel,
      aiPredictedOccupancy: aiPredictedOccupancy ?? this.aiPredictedOccupancy,
      aiPredictedSurgeStatus: aiPredictedSurgeStatus ?? this.aiPredictedSurgeStatus,
      aiModelLabel: aiModelLabel ?? this.aiModelLabel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'bus_id': busId,
      'license_plate': licensePlate,
      'model_name': modelName,
      'route_code': routeCode,
      'route_name': routeName,
      'capacity': capacity,
      'passenger_count': passengerCount,
      'occupancy_percentage': occupancyPercentage,
      'occupancy_status': occupancyStatus,
      'is_overcrowded': isOvercrowded,
      'source': source,
      'bus_operational_status': busOperationalStatus,
      'last_updated': lastUpdated.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'speed_kmh': speedKmH,
      'heading_deg': headingDegrees,
      'next_stop_name': nextStopName,
      'eta_minutes': etaMinutes,
    };
  }
}
