/// Operational analytics summary model returned by GET /analytics/summary.
class AnalyticsModel {
  final int totalActiveBuses;
  final double fleetAverageOccupancy;
  final String systemCrowdLevel;
  final int totalRoutes;
  final Map<String, int> crowdBreakdown;
  final String? mostCrowdedBus;
  final String? leastCrowdedBus;
  final DateTime generatedAt;
  final bool isDemoData;

  const AnalyticsModel({
    required this.totalActiveBuses,
    required this.fleetAverageOccupancy,
    required this.systemCrowdLevel,
    required this.totalRoutes,
    required this.crowdBreakdown,
    this.mostCrowdedBus,
    this.leastCrowdedBus,
    required this.generatedAt,
    this.isDemoData = false,
  });

  factory AnalyticsModel.fromJson(Map<String, dynamic> json, {bool isDemo = false}) {
    DateTime parsedDate;
    try {
      parsedDate = json['generated_at'] != null
          ? DateTime.parse(json['generated_at'] as String)
          : DateTime.now().toUtc();
    } catch (_) {
      parsedDate = DateTime.now().toUtc();
    }

    final breakdown = <String, int>{
      'LOW': 0,
      'MODERATE': 0,
      'HIGH': 0,
      'FULL': 0,
      'OVERCROWDED': 0,
    };

    if (json['crowd_breakdown'] != null && json['crowd_breakdown'] is Map) {
      json['crowd_breakdown'].forEach((k, v) {
        if (v is num) {
          breakdown[k.toString().toUpperCase()] = v.toInt();
        }
      });
    }

    return AnalyticsModel(
      totalActiveBuses: (json['total_active_buses'] as num?)?.toInt() ?? 0,
      fleetAverageOccupancy: (json['fleet_average_occupancy'] as num?)?.toDouble() ?? 0.0,
      systemCrowdLevel: json['system_crowd_level'] as String? ?? 'MODERATE',
      totalRoutes: (json['total_routes'] as num?)?.toInt() ?? 0,
      crowdBreakdown: breakdown,
      mostCrowdedBus: json['most_crowded_bus'] as String?,
      leastCrowdedBus: json['least_crowded_bus'] as String?,
      generatedAt: parsedDate,
      isDemoData: isDemo,
    );
  }
}
