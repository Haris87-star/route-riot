import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum DemoScenario {
  normal,
  peakHour,
  overcrowdingSurge,
  passengerRedirection,
}

class DemoBus {
  final String busId;
  final String routeCode;
  final String corridorName;
  final String currentStop;
  final String nextStop;
  final int passengerCount;
  final int capacity;
  final double speedKmh;
  final double x; // Relative coordinate 0.0 - 1.0 for vector map
  final double y;
  final String licensePlate;
  final String? alternativeRouteCode;
  final String? alternativeBenefit;

  const DemoBus({
    required this.busId,
    required this.routeCode,
    required this.corridorName,
    required this.currentStop,
    required this.nextStop,
    required this.passengerCount,
    required this.capacity,
    required this.speedKmh,
    required this.x,
    required this.y,
    required this.licensePlate,
    this.alternativeRouteCode,
    this.alternativeBenefit,
  });

  double get occupancyRatio => capacity > 0 ? passengerCount / capacity : 0.0;
  int get occupancyPercentage => (occupancyRatio * 100).round();

  String get crowdStatus {
    if (occupancyRatio < 0.50) return 'LOW';
    if (occupancyRatio < 0.75) return 'MODERATE';
    if (occupancyRatio < 0.90) return 'HIGH';
    return 'CRUSH';
  }

  DemoBus copyWith({
    String? busId,
    String? routeCode,
    String? corridorName,
    String? currentStop,
    String? nextStop,
    int? passengerCount,
    int? capacity,
    double? speedKmh,
    double? x,
    double? y,
    String? licensePlate,
    String? alternativeRouteCode,
    String? alternativeBenefit,
  }) {
    return DemoBus(
      busId: busId ?? this.busId,
      routeCode: routeCode ?? this.routeCode,
      corridorName: corridorName ?? this.corridorName,
      currentStop: currentStop ?? this.currentStop,
      nextStop: nextStop ?? this.nextStop,
      passengerCount: passengerCount ?? this.passengerCount,
      capacity: capacity ?? this.capacity,
      speedKmh: speedKmh ?? this.speedKmh,
      x: x ?? this.x,
      y: y ?? this.y,
      licensePlate: licensePlate ?? this.licensePlate,
      alternativeRouteCode: alternativeRouteCode ?? this.alternativeRouteCode,
      alternativeBenefit: alternativeBenefit ?? this.alternativeBenefit,
    );
  }
}

class DemoState {
  final DemoScenario scenario;
  final List<DemoBus> buses;
  final bool redirectionActive;
  final double redirectionThreshold;
  final bool isKannada;
  final int simStep;
  final String? selectedBusId;

  const DemoState({
    required this.scenario,
    required this.buses,
    required this.redirectionActive,
    required this.redirectionThreshold,
    required this.isKannada,
    required this.simStep,
    this.selectedBusId,
  });

  DemoState copyWith({
    DemoScenario? scenario,
    List<DemoBus>? buses,
    bool? redirectionActive,
    double? redirectionThreshold,
    bool? isKannada,
    int? simStep,
    String? selectedBusId,
  }) {
    return DemoState(
      scenario: scenario ?? this.scenario,
      buses: buses ?? this.buses,
      redirectionActive: redirectionActive ?? this.redirectionActive,
      redirectionThreshold: redirectionThreshold ?? this.redirectionThreshold,
      isKannada: isKannada ?? this.isKannada,
      simStep: simStep ?? this.simStep,
      selectedBusId: selectedBusId ?? this.selectedBusId,
    );
  }
}

class DemoEngineNotifier extends StateNotifier<DemoState> {
  Timer? _ticker;

  DemoEngineNotifier() : super(_initialBaseline()) {
    _startTicker();
  }

  static DemoState _initialBaseline() {
    return const DemoState(
      scenario: DemoScenario.normal,
      redirectionActive: false,
      redirectionThreshold: 0.75,
      isKannada: false,
      simStep: 0,
      buses: [
        DemoBus(
          busId: 'BMTC_356C_VAJRA',
          routeCode: '356-C',
          corridorName: 'Majestic ↔ Electronic City (BETL Flyover)',
          currentStop: 'St. John Hospital',
          nextStop: 'Central Silk Board',
          passengerCount: 22,
          capacity: 55,
          speedKmh: 42.5,
          x: 0.52,
          y: 0.48,
          licensePlate: 'KA-57-EV-0914',
          alternativeRouteCode: '356-CW (Express Bypass)',
          alternativeBenefit: 'Bypasses Silk Board bottleneck via elevated flyover (saves 22 mins)',
        ),
        DemoBus(
          busId: 'BMTC_500D_VOLVO',
          routeCode: '500-D',
          corridorName: 'Hebbal ↔ Central Silk Board (Outer Ring Road)',
          currentStop: 'Marathahalli Bridge',
          nextStop: 'Bellandur EcoSpace',
          passengerCount: 26,
          capacity: 50,
          speedKmh: 36.0,
          x: 0.68,
          y: 0.38,
          licensePlate: 'KA-01-FB-5589',
          alternativeRouteCode: 'METRO-YEL + Feeder F-1',
          alternativeBenefit: 'Guaranteed AC low crowd (38% capacity) via elevated Yellow Line',
        ),
        DemoBus(
          busId: 'BMTC_335E_ITPL',
          routeCode: '335-E',
          corridorName: 'Majestic ↔ Kadugodi (ITPL Tech Corridor)',
          currentStop: 'HAL Main Gate',
          nextStop: 'Kundalahalli Gate',
          passengerCount: 19,
          capacity: 50,
          speedKmh: 31.2,
          x: 0.62,
          y: 0.28,
          licensePlate: 'KA-01-EQ-4421',
          alternativeRouteCode: 'PURPLE-LINE Metro + G-2',
          alternativeBenefit: 'Bypasses Old Airport Road jam with high frequency rail',
        ),
        DemoBus(
          busId: 'BMTC_G2_CORONA',
          routeCode: 'G-2',
          corridorName: 'Brigade Road ↔ Bannerghatta National Park',
          currentStop: 'Dairy Circle',
          nextStop: 'Jayadeva Underpass',
          passengerCount: 18,
          capacity: 45,
          speedKmh: 38.0,
          x: 0.45,
          y: 0.62,
          licensePlate: 'KA-01-F-9022',
        ),
      ],
    );
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 4), (_) {
      stepSimulation();
    });
  }

  void stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void startTicker() {
    _startTicker();
  }

  void toggleLanguage() {
    state = state.copyWith(isKannada: !state.isKannada);
  }

  void selectBus(String? busId) {
    state = state.copyWith(selectedBusId: busId);
  }

  void setThreshold(double threshold) {
    state = state.copyWith(redirectionThreshold: threshold);
    _evaluateRedirection();
  }

  void setScenario(DemoScenario scenario) {
    switch (scenario) {
      case DemoScenario.normal:
        state = state.copyWith(
          scenario: DemoScenario.normal,
          redirectionActive: false,
          buses: [
            state.buses[0].copyWith(passengerCount: 22, speedKmh: 42.5),
            state.buses[1].copyWith(passengerCount: 24, speedKmh: 38.0),
            state.buses[2].copyWith(passengerCount: 20, speedKmh: 34.0),
            state.buses[3].copyWith(passengerCount: 18, speedKmh: 40.0),
          ],
        );
        break;

      case DemoScenario.peakHour:
        state = state.copyWith(
          scenario: DemoScenario.peakHour,
          redirectionActive: false,
          buses: [
            state.buses[0].copyWith(passengerCount: 38, speedKmh: 24.0), // ~69%
            state.buses[1].copyWith(passengerCount: 36, speedKmh: 22.0), // 72%
            state.buses[2].copyWith(passengerCount: 35, speedKmh: 21.0), // 70%
            state.buses[3].copyWith(passengerCount: 30, speedKmh: 25.0),
          ],
        );
        break;

      case DemoScenario.overcrowdingSurge:
        state = state.copyWith(
          scenario: DemoScenario.overcrowdingSurge,
          redirectionActive: false,
          buses: [
            state.buses[0].copyWith(passengerCount: 51, speedKmh: 14.0), // 92% CRUSH
            state.buses[1].copyWith(passengerCount: 47, speedKmh: 16.0), // 94% CRUSH
            state.buses[2].copyWith(passengerCount: 46, speedKmh: 15.0), // 92% CRUSH
            state.buses[3].copyWith(passengerCount: 38, speedKmh: 20.0),
          ],
        );
        break;

      case DemoScenario.passengerRedirection:
        state = state.copyWith(
          scenario: DemoScenario.passengerRedirection,
          redirectionActive: true,
          buses: [
            state.buses[0].copyWith(passengerCount: 52, speedKmh: 12.0), // 94% CRUSH
            state.buses[1].copyWith(passengerCount: 48, speedKmh: 14.0),
            state.buses[2].copyWith(passengerCount: 46, speedKmh: 15.0),
            state.buses[3].copyWith(passengerCount: 39, speedKmh: 18.0),
          ],
        );
        break;
    }
    _evaluateRedirection();
  }

  void resetDemo() {
    state = _initialBaseline();
  }

  void stepSimulation() {
    final nextStep = state.simStep + 1;
    // Animate bus positions along slight paths
    final updatedBuses = state.buses.map((b) {
      double deltaX = (nextStep % 2 == 0 ? 0.008 : -0.005);
      double deltaY = (nextStep % 3 == 0 ? 0.006 : -0.004);
      double newX = (b.x + deltaX).clamp(0.25, 0.85);
      double newY = (b.y + deltaY).clamp(0.20, 0.80);

      // Minor realistic fluctuation in passengers (+/- 1-2 boarding/alighting)
      int pDelta = 0;
      if (state.scenario == DemoScenario.normal) {
        pDelta = (nextStep % 3 == 0) ? 1 : ((nextStep % 5 == 0) ? -1 : 0);
      } else if (state.scenario == DemoScenario.peakHour) {
        pDelta = (nextStep % 2 == 0) ? 1 : 0;
      }
      int newP = (b.passengerCount + pDelta).clamp(5, b.capacity);

      return b.copyWith(
        x: newX,
        y: newY,
        passengerCount: newP,
      );
    }).toList();

    state = state.copyWith(
      simStep: nextStep,
      buses: updatedBuses,
    );
    _evaluateRedirection();
  }

  void _evaluateRedirection() {
    final hasOvercrowded = state.buses.any((b) => b.occupancyRatio >= state.redirectionThreshold);
    if (state.scenario == DemoScenario.passengerRedirection || hasOvercrowded) {
      state = state.copyWith(redirectionActive: true);
    } else {
      state = state.copyWith(redirectionActive: false);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final demoEngineProvider = StateNotifierProvider<DemoEngineNotifier, DemoState>((ref) {
  return DemoEngineNotifier();
});
