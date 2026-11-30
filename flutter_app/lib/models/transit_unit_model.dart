import 'dart:math';
import 'package:flutter/material.dart';

/// Enum representing the public transit agency / transportation mode
enum TransitOperator {
  bmtc,       // Bengaluru Metropolitan Transport Corporation
  ksrtc,      // Karnataka State Road Transport Corporation
  metro,      // Namma Metro (BMRCL)
  train,      // Indian Railways / South Western Railway (SWR Suburban)
  interchange // Multi-modal transit hub
}

/// Represents any real-time multi-modal transit vehicle or unit in Bengaluru
class TransitUnitModel {
  final String id;
  final TransitOperator operator;
  final String operatorLabel;
  final String unitCode;
  final String modelName;
  final String corridorTitle;
  final double latitude;
  final double longitude;
  final double speedKmH;
  final int capacity;
  final int passengerCount;
  final double occupancyPercentage;
  final String occupancyStatus; // 'LOW', 'MODERATE', 'CRUSH'
  final String nextStopOrPlatform;
  final int etaMinutes;
  final Color primaryColor;
  final String licenseOrTrainNumber;
  final bool isExpressDetour;
  final List<String> routeStops;
  final String originStop;
  final String destinationStop;
  final String scheduledTime;
  final double fareInRupees;

  // Dual Prediction Intelligence (100% Real Live YOLO26n + Real BMTC XGBoost ML)
  final bool hasLiveDetection;
  final bool hasLivePrediction;
  final String? stopId;
  final double? inferenceMs;
  final int yoloHeadcount;
  final int yoloCapacity;
  final double yoloOccupancyPercentage;
  final String yoloOccupancyStatus; // 'LOW', 'MODERATE', 'HIGH', 'CRUSH', 'AWAITING_CAMERA'
  final String yoloModelLabel;
  final double aiPredictedOccupancy;
  final String aiPredictedSurgeStatus;
  final String aiModelLabel;
  final String? detourRecommendation;

  const TransitUnitModel({
    required this.id,
    required this.operator,
    required this.operatorLabel,
    required this.unitCode,
    required this.modelName,
    required this.corridorTitle,
    required this.latitude,
    required this.longitude,
    required this.speedKmH,
    required this.capacity,
    required this.passengerCount,
    required this.occupancyPercentage,
    required this.occupancyStatus,
    required this.nextStopOrPlatform,
    required this.etaMinutes,
    required this.primaryColor,
    required this.licenseOrTrainNumber,
    this.isExpressDetour = false,
    this.routeStops = const [],
    this.originStop = '',
    this.destinationStop = '',
    this.scheduledTime = '--:--',
    this.fareInRupees = 0.0,
    this.hasLiveDetection = false,
    this.hasLivePrediction = false,
    this.stopId,
    this.inferenceMs,
    int? yoloHeadcount,
    int? yoloCapacity,
    double? yoloOccupancyPercentage,
    String? yoloOccupancyStatus,
    this.yoloModelLabel = 'Awaiting Live Bus Camera',
    double? aiPredictedOccupancy,
    this.aiPredictedSurgeStatus = 'NO_LIVE_FORECAST',
    this.aiModelLabel = 'RouteRiot-BMTC-XGBOOST-v1.1',
    this.detourRecommendation,
  })  : yoloHeadcount = yoloHeadcount ?? passengerCount,
        yoloCapacity = yoloCapacity ?? capacity,
        yoloOccupancyPercentage = yoloOccupancyPercentage ?? occupancyPercentage,
        yoloOccupancyStatus = yoloOccupancyStatus ?? occupancyStatus,
        aiPredictedOccupancy = aiPredictedOccupancy ?? 0.0;

  int get availableSeats => (capacity - passengerCount).clamp(0, capacity);

  String get operatorBadge {
    switch (operator) {
      case TransitOperator.bmtc:
        return 'BMTC CIVIC';
      case TransitOperator.ksrtc:
        return 'KSRTC STATE';
      case TransitOperator.metro:
        return 'NAMMA METRO';
      case TransitOperator.train:
        return 'INDIAN RAILWAYS';
      case TransitOperator.interchange:
        return 'TRANSIT HUB';
    }
  }

  IconData get icon {
    switch (operator) {
      case TransitOperator.bmtc:
        return Icons.directions_bus_rounded;
      case TransitOperator.ksrtc:
        return Icons.airport_shuttle_rounded;
      case TransitOperator.metro:
        return Icons.subway_rounded;
      case TransitOperator.train:
        return Icons.train_rounded;
      case TransitOperator.interchange:
        return Icons.hub_rounded;
    }
  }

  /// Calculates accurate distance in meters from given coordinates
  double distanceToUserMeters(double fromLat, double fromLng) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = (fromLat - latitude) * (pi / 180.0);
    final double dLon = (fromLng - longitude) * (pi / 180.0);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(latitude * (pi / 180.0)) *
            cos(fromLat * (pi / 180.0)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  TransitUnitModel copyWith({
    String? id,
    TransitOperator? operator,
    String? operatorLabel,
    String? unitCode,
    String? modelName,
    String? corridorTitle,
    double? latitude,
    double? longitude,
    double? speedKmH,
    int? capacity,
    int? passengerCount,
    double? occupancyPercentage,
    String? occupancyStatus,
    String? nextStopOrPlatform,
    int? etaMinutes,
    Color? primaryColor,
    String? licenseOrTrainNumber,
    bool? isExpressDetour,
    List<String>? routeStops,
    String? originStop,
    String? destinationStop,
    String? scheduledTime,
    double? fareInRupees,
    bool? hasLiveDetection,
    bool? hasLivePrediction,
    String? stopId,
    double? inferenceMs,
    int? yoloHeadcount,
    int? yoloCapacity,
    double? yoloOccupancyPercentage,
    String? yoloOccupancyStatus,
    String? yoloModelLabel,
    double? aiPredictedOccupancy,
    String? aiPredictedSurgeStatus,
    String? aiModelLabel,
    String? detourRecommendation,
  }) {
    return TransitUnitModel(
      id: id ?? this.id,
      operator: operator ?? this.operator,
      operatorLabel: operatorLabel ?? this.operatorLabel,
      unitCode: unitCode ?? this.unitCode,
      modelName: modelName ?? this.modelName,
      corridorTitle: corridorTitle ?? this.corridorTitle,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speedKmH: speedKmH ?? this.speedKmH,
      capacity: capacity ?? this.capacity,
      passengerCount: passengerCount ?? this.passengerCount,
      occupancyPercentage: occupancyPercentage ?? this.occupancyPercentage,
      occupancyStatus: occupancyStatus ?? this.occupancyStatus,
      nextStopOrPlatform: nextStopOrPlatform ?? this.nextStopOrPlatform,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      primaryColor: primaryColor ?? this.primaryColor,
      licenseOrTrainNumber: licenseOrTrainNumber ?? this.licenseOrTrainNumber,
      isExpressDetour: isExpressDetour ?? this.isExpressDetour,
      routeStops: routeStops ?? this.routeStops,
      originStop: originStop ?? this.originStop,
      destinationStop: destinationStop ?? this.destinationStop,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      fareInRupees: fareInRupees ?? this.fareInRupees,
      hasLiveDetection: hasLiveDetection ?? this.hasLiveDetection,
      hasLivePrediction: hasLivePrediction ?? this.hasLivePrediction,
      stopId: stopId ?? this.stopId,
      inferenceMs: inferenceMs ?? this.inferenceMs,
      yoloHeadcount: yoloHeadcount ?? this.yoloHeadcount,
      yoloCapacity: yoloCapacity ?? this.yoloCapacity,
      yoloOccupancyPercentage: yoloOccupancyPercentage ?? this.yoloOccupancyPercentage,
      yoloOccupancyStatus: yoloOccupancyStatus ?? this.yoloOccupancyStatus,
      yoloModelLabel: yoloModelLabel ?? this.yoloModelLabel,
      aiPredictedOccupancy: aiPredictedOccupancy ?? this.aiPredictedOccupancy,
      aiPredictedSurgeStatus: aiPredictedSurgeStatus ?? this.aiPredictedSurgeStatus,
      aiModelLabel: aiModelLabel ?? this.aiModelLabel,
      detourRecommendation: detourRecommendation ?? this.detourRecommendation,
    );
  }
}
