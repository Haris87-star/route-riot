enum OccupancyStatus {
  low,
  moderate,
  high,
  full;

  static OccupancyStatus fromString(String val) {
    switch (val.toUpperCase()) {
      case 'LOW':
        return OccupancyStatus.low;
      case 'MODERATE':
        return OccupancyStatus.moderate;
      case 'HIGH':
        return OccupancyStatus.high;
      case 'FULL':
        return OccupancyStatus.full;
      default:
        return OccupancyStatus.moderate;
    }
  }

  String get label {
    switch (this) {
      case OccupancyStatus.low:
        return 'Seats Available';
      case OccupancyStatus.moderate:
        return 'Moderate Crowd';
      case OccupancyStatus.high:
        return 'Standing Room Only';
      case OccupancyStatus.full:
        return 'Packed / Full';
    }
  }
}

class VehicleOccupancyModel {
  final int vehicleId;
  final String vehicleIdentifier;
  final int? routeId;
  final String? routeCode;
  final int capacityTotal;
  final int passengerCount;
  final double capacityPercentage;
  final OccupancyStatus status;
  final DateTime lastUpdated;

  VehicleOccupancyModel({
    required this.vehicleId,
    required this.vehicleIdentifier,
    this.routeId,
    this.routeCode,
    required this.capacityTotal,
    required this.passengerCount,
    required this.capacityPercentage,
    required this.status,
    required this.lastUpdated,
  });

  factory VehicleOccupancyModel.fromJson(Map<String, dynamic> json) {
    return VehicleOccupancyModel(
      vehicleId: json['vehicle_id'] ?? 0,
      vehicleIdentifier: json['vehicle_identifier'] ?? '',
      routeId: json['route_id'],
      routeCode: json['route_code'],
      capacityTotal: json['capacity_total'] ?? 60,
      passengerCount: json['passenger_count'] ?? 0,
      capacityPercentage: (json['capacity_percentage'] as num?)?.toDouble() ?? 0.0,
      status: OccupancyStatus.fromString(json['status'] ?? 'LOW'),
      lastUpdated: json['last_updated'] != null
          ? DateTime.tryParse(json['last_updated']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
