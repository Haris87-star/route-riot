import 'package:dio/dio.dart';
import '../core/constants/api_constants.dart';

/// Production-grade Dio networking client for Route Riot FastAPI backend.
class ApiClient {
  late final Dio _dio;
  String _baseUrl;
  final String? Function()? tokenProvider;
  @Deprecated('Legacy static keys removed; use JWT Bearer authentication')
  final String? adminApiKey;
  @Deprecated('Hardware ingestion credentials must never be embedded in mobile applications')
  final String? sensorApiKey;

  ApiClient({
    String? baseUrl,
    this.tokenProvider,
    this.adminApiKey,
    this.sensorApiKey,
  }) : _baseUrl = baseUrl ?? ApiConstants.defaultBaseUrl {
    _initDio();
  }

  void _initDio() {
    final Map<String, dynamic> defaultHeaders = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Client-Platform': 'Flutter-Mobile',
      'Connection': 'keep-alive',
    };

    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        headers: defaultHeaders,
      ),
    );

    // Logging & Auth & Error Interceptor with Automatic Multi-IP Failover
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Attach Authorization Bearer token from tokenProvider if available
          if (tokenProvider != null) {
            final token = tokenProvider!();
            if (token != null && token.isNotEmpty && !options.headers.containsKey('Authorization')) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          return handler.next(response);
        },
        onError: (DioException e, handler) async {
          if (e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.connectionError) {
            final switched = await probeAndSwitchToLiveServer();
            if (switched) {
              try {
                final opts = e.requestOptions;
                opts.baseUrl = _baseUrl;
                final cloneReq = await _dio.request(
                  opts.path,
                  options: Options(
                    method: opts.method,
                    headers: opts.headers,
                    contentType: opts.contentType,
                    responseType: opts.responseType,
                  ),
                  data: opts.data,
                  queryParameters: opts.queryParameters,
                );
                return handler.resolve(cloneReq);
              } catch (_) {}
            }
          }
          return handler.next(e);
        },
      ),
    );
  }

  String get baseUrl => _baseUrl;

  bool _isProbingCandidates = false;

  /// Probes candidate IPs across Wi-Fi networks to seamlessly switch to whichever IP runs FastAPI
  Future<bool> probeAndSwitchToLiveServer() async {
    if (_isProbingCandidates) return false;
    _isProbingCandidates = true;
    try {
      for (final candidate in ApiConstants.candidateBaseUrls) {
        try {
          final testDio = Dio(BaseOptions(
            baseUrl: candidate,
            connectTimeout: const Duration(milliseconds: 1000),
            receiveTimeout: const Duration(milliseconds: 1500),
          ));
          final res = await testDio.get(ApiConstants.healthEndpoint);
          if (res.statusCode == 200) {
            if (_baseUrl != candidate) {
              updateBaseUrl(candidate);
            }
            _isProbingCandidates = false;
            return true;
          }
        } catch (_) {}
      }
    } finally {
      _isProbingCandidates = false;
    }
    return false;
  }

  void updateBaseUrl(String newUrl) {
    var sanitized = newUrl.trim();
    if (sanitized.endsWith('/')) {
      sanitized = sanitized.substring(0, sanitized.length - 1);
    }
    _baseUrl = sanitized;
    _dio.options.baseUrl = _baseUrl;
  }

  // Endpoints Implementation

  Future<Response> checkHealth() async {
    try {
      return await _dio.get(ApiConstants.healthEndpoint);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError) {
        final switched = await probeAndSwitchToLiveServer();
        if (switched) {
          return await _dio.get(ApiConstants.healthEndpoint);
        }
      }
      rethrow;
    }
  }

  Future<Response> getBusStatusList() async {
    return await _dio.get(ApiConstants.busStatusEndpoint);
  }

  Future<Response> getBusStatus(String busId) async {
    return await _dio.get('${ApiConstants.busStatusEndpoint}/$busId');
  }

  Future<Response> getRoutes() async {
    return await _dio.get(ApiConstants.routesEndpoint);
  }

  Future<Response> getAnalyticsSummary() async {
    return await _dio.get(ApiConstants.analyticsSummaryEndpoint);
  }

  Future<Response> postOccupancy({
    required String busId,
    required int passengerCount,
    required int capacity,
    String source = 'YOLO11N_BYTETRACK_LIVE',
  }) async {
    return await _dio.post(ApiConstants.occupancyEndpoint, data: {
      'bus_id': busId,
      'passenger_count': passengerCount,
      'capacity': capacity,
      'source': source,
    });
  }

  Future<Response> predictCrowding({
    String? busId,
    String? routeId,
    int horizonHours = 4,
    double? currentOccupancy,
  }) async {
    final payload = <String, dynamic>{
      'horizon_hours': horizonHours,
    };
    if (busId != null && busId.isNotEmpty) payload['bus_id'] = busId;
    if (routeId != null && routeId.isNotEmpty) payload['route_id'] = routeId;
    if (currentOccupancy != null) payload['current_occupancy'] = currentOccupancy;

    return await _dio.post(ApiConstants.predictEndpoint, data: payload);
  }

  /// Triggers real YOLO26n + ByteTrack + XGBoost inference on a live camera/IP camera snapshot
  /// tagged to any Bengaluru bus stop and BMTC route.
  Future<Response> detectCameraSnapshot({
    String cameraSource = '0',
    String busId = 'BMTC_356C_VAJRA',
    String? routeId = '356C',
    String? stopId,
    String? stopName,
    double? latitude,
    double? longitude,
    int capacity = 55,
    double confThreshold = 0.45,
    double iouThreshold = 0.45,
    bool includeAnnotatedImage = false,
  }) async {
    return await _dio.post(ApiConstants.detectCameraSnapshotEndpoint, data: {
      'camera_source': cameraSource,
      'bus_id': busId,
      'route_id': routeId,
      if (stopId != null) 'stop_id': stopId,
      if (stopName != null) 'stop_name': stopName,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'capacity': capacity,
      'conf_threshold': confThreshold,
      'iou_threshold': iouThreshold,
      'include_annotated_image': includeAnnotatedImage,
    });
  }

  /// Sends a live camera frame (e.g. from mobile phone camera) for real-time YOLO26n + ByteTrack detection & ML forecast
  Future<Response> detectFrame({
    required String imageBase64,
    String busId = 'BMTC_356C_VAJRA',
    String? routeId = '356C',
    String? cameraSource = 'Phone Hardware Camera (Rear)',
    String? stopId,
    String? stopName,
    double? latitude,
    double? longitude,
    int capacity = 55,
    double confThreshold = 0.45,
    double iouThreshold = 0.45,
    bool persist = true,
    bool includeAnnotatedImage = true,
  }) async {
    return await _dio.post(ApiConstants.detectFrameEndpoint, data: {
      'image_base64': imageBase64,
      'bus_id': busId,
      'route_id': routeId,
      if (cameraSource != null) 'camera_source': cameraSource,
      if (stopId != null) 'stop_id': stopId,
      if (stopName != null) 'stop_name': stopName,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'capacity': capacity,
      'conf_threshold': confThreshold,
      'iou_threshold': iouThreshold,
      'persist': persist,
      'include_annotated_image': includeAnnotatedImage,
    });
  }

  /// Starts continuous live video tracking on backend
  Future<Response> startLiveVideoTracking({
    String cameraSource = 'inbuilt',
    String busId = 'BMTC_356C_VAJRA',
    String? routeId = '356C',
    String? stopId,
    String? stopName,
    double? latitude,
    double? longitude,
    int capacity = 55,
    double intervalSeconds = 1.5,
  }) async {
    return await _dio.post(
      '${ApiConstants.detectEndpoint}/tracking/start',
      data: {
        'camera_source': cameraSource,
        'bus_id': busId,
        'route_id': routeId,
        if (stopId != null) 'stop_id': stopId,
        if (stopName != null) 'stop_name': stopName,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'capacity': capacity,
        'interval_seconds': intervalSeconds,
      },
    );
  }

  /// Stops continuous live video tracking on backend
  Future<Response> stopLiveVideoTracking() async {
    return await _dio.post('${ApiConstants.detectEndpoint}/tracking/stop');
  }

  /// Gets status of continuous live video tracking
  Future<Response> getLiveVideoTrackingStatus() async {
    return await _dio.get('${ApiConstants.detectEndpoint}/tracking/status');
  }

  /// Fetches the latest real YOLO detection + XGBoost prediction from backend memory
  Future<Response> getLatestDetection() async {
    return await _dio.get(ApiConstants.detectLatestEndpoint);
  }

  /// Fetches ALL active real live bus camera detections across Bengaluru
  Future<Response> getAllLiveDetections() async {
    return await _dio.get(ApiConstants.detectAllEndpoint);
  }

  /// Fetches real live bus detections + real BMTC XGBoost ML predictions for ANY Bengaluru bus stop
  Future<Response> getStopLiveTelemetry({
    required String stopId,
    required List<String> connectedRoutes,
  }) async {
    return await _dio.get(
      '${ApiConstants.detectStopEndpoint}/$stopId',
      queryParameters: {
        if (connectedRoutes.isNotEmpty) 'routes': connectedRoutes.join(','),
      },
    );
  }

  /// Runs real BMTC XGBoost ML predictions for multiple routes serving a bus stop
  Future<Response> predictBatch({
    required List<String> routes,
    int horizonHours = 4,
  }) async {
    return await _dio.post(ApiConstants.predictBatchEndpoint, data: {
      'routes': routes,
      'horizon_hours': horizonHours,
    });
  }

  /// Queries backend Bengaluru 10,127-stop spatial registry within map viewport
  Future<Response> getStopsInViewport({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
    int limit = 200,
  }) async {
    return await _dio.get(
      '${ApiConstants.stopsEndpoint}/viewport',
      queryParameters: {
        'min_lat': minLat,
        'max_lat': maxLat,
        'min_lng': minLng,
        'max_lng': maxLng,
        'limit': limit,
      },
    );
  }

  /// Searches all 10,127 Bengaluru bus stops on backend
  Future<Response> searchBackendStops(String query, {String? zone, int limit = 60}) async {
    return await _dio.get(
      '${ApiConstants.stopsEndpoint}/search',
      queryParameters: {
        'q': query,
        if (zone != null && zone != 'ALL') 'zone': zone,
        'limit': limit,
      },
    );
  }

  /// Fetches complete official BMTC route details, GPS stop polyline, live GPS bus positions, & crowd forecast
  Future<Response> trackRouteLive(String routeCode, {String? direction}) async {
    final encoded = Uri.encodeComponent(routeCode.trim());
    return await _dio.get(
      '${ApiConstants.stopsEndpoint}/bus/track/$encoded',
      queryParameters: {
        if (direction != null && direction.isNotEmpty) 'direction': direction,
      },
    );
  }

  /// Publishes real live GPS coordinates from a bus device / Admin phone for live tracking
  Future<Response> postBusGps({
    required String busId,
    required String routeCode,
    required double latitude,
    required double longitude,
    double speedKmH = 0.0,
    double heading = 0.0,
    String? currentStop,
  }) async {
    return await _dio.post(
      '${ApiConstants.stopsEndpoint}/bus/gps',
      data: {
        'bus_id': busId,
        'route_code': routeCode,
        'latitude': latitude,
        'longitude': longitude,
        'speed_kmh': speedKmH,
        'heading': heading,
        if (currentStop != null) 'current_stop': currentStop,
      },
    );
  }

  /// Fetches real-time BMTC live GPS vehicles from official/reclaim tracking network
  Future<Response> getLiveBmtcVehicles({
    String? routeCode,
    double? minLat,
    double? maxLat,
    double? minLng,
    double? maxLng,
    double? nearLat,
    double? nearLng,
    int limit = 150,
  }) async {
    final qp = <String, dynamic>{'limit': limit};
    if (routeCode != null && routeCode.isNotEmpty) qp['route_code'] = routeCode;
    if (minLat != null) qp['min_lat'] = minLat;
    if (maxLat != null) qp['max_lat'] = maxLat;
    if (minLng != null) qp['min_lng'] = minLng;
    if (maxLng != null) qp['max_lng'] = maxLng;
    if (nearLat != null) qp['near_lat'] = nearLat;
    if (nearLng != null) qp['near_lng'] = nearLng;
    return await _dio.get('${ApiConstants.stopsEndpoint}/live-vehicles', queryParameters: qp);
  }

  /// Lists all buses currently broadcasting real live GPS across Bengaluru
  Future<Response> getAllLiveGpsBuses() async {
    return await _dio.get('${ApiConstants.stopsEndpoint}/bus/gps/all');
  }

  /// Calculates official BMTC stage fares (Ordinary, Vajra, Vayu Vajra)
  Future<Response> calculateFare({
    String? originId,
    String? destinationId,
    double? distanceKm,
    String serviceType = 'ORDINARY',
    int passengers = 1,
  }) async {
    return await _dio.get(
      '${ApiConstants.stopsEndpoint}/fare',
      queryParameters: {
        if (originId != null && originId.isNotEmpty) 'origin_id': originId,
        if (destinationId != null && destinationId.isNotEmpty) 'destination_id': destinationId,
        if (distanceKm != null) 'distance_km': distanceKm,
        'service_type': serviceType,
        'passengers': passengers,
      },
    );
  }

  /// Fetches live BMTC arterial corridor crowd heatmap polylines
  Future<Response> getCorridorsHeatmap() async {
    return await _dio.get('${ApiConstants.stopsEndpoint}/corridors/heatmap');
  }

  /// Fetches physical and simulated hardware sensor connectivity metrics
  Future<Response> getSensorStatus() async {
    return await _dio.get('/sensors/status');
  }

  /// Sends an authenticated admin simulated ESP32 sensor event (is_simulated explicitly true)
  Future<Response> simulateSensorEvent({
    required String sensorId,
    required String busId,
    required String eventType,
    int countDelta = 1,
    int currentHeadcount = 25,
    double distanceMm = 280.0,
    double confidence = 0.98,
    String doorState = 'UNKNOWN',
  }) async {
    return await _dio.post(
      '/sensors/simulate',
      data: {
        'sensor_id': sensorId,
        'bus_id': busId,
        'event_type': eventType,
        'count_delta': countDelta,
        'current_headcount': currentHeadcount,
        'confidence_score': confidence,
        'distance_measurement_mm': distanceMm,
        'door_state': doorState,
        'is_simulated': true,
        'event_id': 'ADMIN_SIM_${DateTime.now().millisecondsSinceEpoch}',
      },
    );
  }

  /// Plans multi-modal journey with live crowd bypass prioritization
  Future<Response> planJourney({
    required String originId,
    required String destinationId,
    String priority = 'LEAST_CROWDED',
  }) async {
    return await _dio.get(
      '${ApiConstants.stopsEndpoint}/plan',
      queryParameters: {
        'origin_id': originId,
        'destination_id': destinationId,
        'priority': priority,
      },
    );
  }
}
