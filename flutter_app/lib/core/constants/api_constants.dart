import 'package:flutter/foundation.dart';

/// Route Riot Network & API Constants
class ApiConstants {
  /// Default backend base URL depending on execution environment
  static String get defaultBaseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }
    return 'http://10.171.237.225:8000';
  }

  /// Candidate IP addresses for multi-device Wi-Fi sync (discovers active server automatically)
  static const List<String> candidateBaseUrls = [
    'http://10.171.237.225:8000',
    'http://10.99.158.191:8000',
    'http://10.181.92.161:8000',
    'http://10.233.237.161:8000',
    'http://10.0.2.2:8000',
    'http://127.0.0.1:8000',
  ];

  // API Endpoints
  static const String healthEndpoint = '/health';
  static const String busStatusEndpoint = '/bus-status';
  static const String occupancyEndpoint = '/occupancy';
  static const String predictEndpoint = '/predict';
  static const String predictBatchEndpoint = '/predict/batch';
  static const String routesEndpoint = '/routes';
  static const String analyticsSummaryEndpoint = '/analytics/summary';
  static const String sensorDataEndpoint = '/sensor-data';
  static const String detectEndpoint = '/detect';
  static const String detectFrameEndpoint = '/detect/frame';
  static const String detectCameraSnapshotEndpoint = '/detect/camera-snapshot';
  static const String detectLatestEndpoint = '/detect/latest';
  static const String detectAllEndpoint = '/detect/all';
  static const String detectStopEndpoint = '/detect/stop';
  static const String stopsEndpoint = '/stops';

  // Google Maps Platform Integration
  static const String defaultGoogleMapsApiKey = 'AIzaSyRouteRiotCivicTransitMapKey';

  // Network timeouts tuned for ultra-fast live YOLO26n + XGBoost backend inference
  static const Duration connectTimeout = Duration(milliseconds: 2000);
  static const Duration receiveTimeout = Duration(milliseconds: 5000);
}
