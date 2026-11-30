import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:route_riot/services/api_client.dart';
import 'package:route_riot/services/transit_repository.dart';
import 'package:route_riot/models/bus_status_model.dart';

class MockApiClient extends ApiClient {
  bool shouldFail = false;
  int healthCalls = 0;

  MockApiClient() : super(baseUrl: 'http://mock-test:8000');

  @override
  Future<Response> checkHealth() async {
    healthCalls++;
    if (shouldFail) {
      throw DioException(
        requestOptions: RequestOptions(path: '/health'),
        error: 'Network unreachable',
      );
    }
    return Response(
      requestOptions: RequestOptions(path: '/health'),
      statusCode: 200,
      data: {'status': 'ok'},
    );
  }

  @override
  Future<Response> getBusStatusList() async {
    if (shouldFail) {
      throw DioException(
        requestOptions: RequestOptions(path: '/bus-status'),
        error: 'Connection refused',
      );
    }
    return Response(
      requestOptions: RequestOptions(path: '/bus-status'),
      statusCode: 200,
      data: [
        {
          'bus_id': 'BMTC_500D_OFFLINE_TEST',
          'route_code': '500-D',
          'current_stop': 'Central Silk Board',
          'passenger_count': 32,
          'capacity': 50,
          'crowd_status': 'MODERATE',
          'is_live_gps': true,
          'last_updated': '2026-11-30T08:00:00Z',
        }
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Offline Caching & Automatic Reconnection Verification', () {
    late MockApiClient mockApi;

    setUp(() {
      mockApi = MockApiClient();
      SharedPreferences.setMockInitialValues({
        'route_riot_cached_fleet_v1': jsonEncode([
          {
            'bus_id': 'BMTC_CACHED_STORED',
            'route_code': '356-C',
            'current_stop': 'Majestic KBS',
            'passenger_count': 18,
            'capacity': 55,
            'crowd_status': 'LOW',
            'is_live_gps': false,
            'last_updated': '2026-11-30T07:00:00Z',
          }
        ]),
        'route_riot_last_sync_ts_v1': '2026-11-30T07:00:00.000Z',
      });
    });

    test('Loads cached data from SharedPreferences when backend fails', () async {
      mockApi.shouldFail = true;
      final repo = TransitRepository(apiClient: mockApi);

      // Allow async _loadFromStorage to complete
      await Future.delayed(const Duration(milliseconds: 50));

      final fleet = await repo.fetchFleetStatus();

      expect(repo.isOffline, isTrue);
      expect(fleet.isNotEmpty, isTrue);
      expect(fleet.first.busId, equals('BMTC_CACHED_STORED'));
      expect(fleet.first.routeCode, equals('356-C'));
    });

    test('Updates cache and resets offline status upon successful live sync', () async {
      mockApi.shouldFail = false;
      final repo = TransitRepository(apiClient: mockApi);

      await Future.delayed(const Duration(milliseconds: 50));

      final fleet = await repo.fetchFleetStatus();

      expect(repo.isOffline, isFalse);
      expect(fleet.isNotEmpty, isTrue);
      expect(fleet.first.busId, equals('BMTC_500D_OFFLINE_TEST'));

      // Verify written to mock storage
      final prefs = await SharedPreferences.getInstance();
      final storedFleet = prefs.getString('route_riot_cached_fleet_v1');
      expect(storedFleet, isNotNull);
      expect(storedFleet!.contains('BMTC_500D_OFFLINE_TEST'), isTrue);
    });

    test('Ping backend properly detects offline and recovery states', () async {
      final repo = TransitRepository(apiClient: mockApi);

      // Online test
      mockApi.shouldFail = false;
      final onlineResult = await repo.pingBackend();
      expect(onlineResult, isTrue);
      expect(repo.isOffline, isFalse);

      // Offline test
      mockApi.shouldFail = true;
      final offlineResult = await repo.pingBackend();
      expect(offlineResult, isFalse);
      expect(repo.isOffline, isTrue);
    });
  });
}
