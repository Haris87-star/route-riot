/// Single hourly forecast data point produced by BMTC model.
class HourlyForecastPoint {
  final int targetHour;
  final double predictedOccupancyPercentage;
  final String status;
  final double confidence;
  final String recommendation;

  const HourlyForecastPoint({
    required this.targetHour,
    required this.predictedOccupancyPercentage,
    required this.status,
    required this.confidence,
    required this.recommendation,
  });

  factory HourlyForecastPoint.fromJson(Map<String, dynamic> json) {
    return HourlyForecastPoint(
      targetHour: (json['target_hour'] as num?)?.toInt() ?? 0,
      predictedOccupancyPercentage: (json['predicted_occupancy_percentage'] as num?)?.toDouble() ?? 0.0,
      status: json['status'] as String? ?? 'UNKNOWN',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.85,
      recommendation: json['recommendation'] as String? ?? '',
    );
  }
}

/// Comprehensive prediction response structure from POST /predict.
class PredictionModel {
  final String? busId;
  final String? routeId;
  final String predictionAvailability;
  final double? predictedTargetValue;
  final double? predictedOccupancyPercentage;
  final String predictedStatus;
  final double? confidence;
  final int horizonHours;
  final String? recommendation;
  final List<HourlyForecastPoint> hourlyForecast;
  final String modelVersion;
  final DateTime predictionTimestamp;
  final String? message;
  final bool isDemoData;

  const PredictionModel({
    this.busId,
    this.routeId,
    required this.predictionAvailability,
    this.predictedTargetValue,
    this.predictedOccupancyPercentage,
    required this.predictedStatus,
    this.confidence,
    required this.horizonHours,
    this.recommendation,
    required this.hourlyForecast,
    required this.modelVersion,
    required this.predictionTimestamp,
    this.message,
    this.isDemoData = false,
  });

  bool get isAvailable => predictionAvailability == 'AVAILABLE';

  factory PredictionModel.fromJson(Map<String, dynamic> json, {bool isDemo = false}) {
    DateTime parsedDate;
    try {
      final ts = json['prediction_timestamp'] ?? json['generated_at'];
      parsedDate = ts != null ? DateTime.parse(ts as String) : DateTime.now().toUtc();
    } catch (_) {
      parsedDate = DateTime.now().toUtc();
    }

    final forecastList = <HourlyForecastPoint>[];
    if (json['hourly_forecast'] != null && json['hourly_forecast'] is List) {
      for (final pt in json['hourly_forecast']) {
        if (pt is Map<String, dynamic>) {
          forecastList.add(HourlyForecastPoint.fromJson(pt));
        }
      }
    }

    return PredictionModel(
      busId: json['bus_id'] as String?,
      routeId: json['route_id'] as String?,
      predictionAvailability: json['prediction_availability'] as String? ?? 'AVAILABLE',
      predictedTargetValue: (json['predicted_target_value'] as num?)?.toDouble(),
      predictedOccupancyPercentage: (json['predicted_occupancy_percentage'] as num?)?.toDouble(),
      predictedStatus: (json['predicted_status'] as String?)?.toUpperCase() ?? 'UNKNOWN',
      confidence: (json['confidence'] as num?)?.toDouble(),
      horizonHours: (json['horizon_hours'] as num?)?.toInt() ?? 1,
      recommendation: json['recommendation'] as String?,
      hourlyForecast: forecastList,
      modelVersion: json['model_version'] as String? ?? 'RouteRiot-v1.1',
      predictionTimestamp: parsedDate,
      message: json['message'] as String?,
      isDemoData: isDemo,
    );
  }
}
