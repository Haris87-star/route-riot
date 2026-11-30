/// Represents an official transit corridor or route itinerary.
class RouteModel {
  final int id;
  final String code;
  final String name;
  final String? description;
  final String mode;
  final String startStop;
  final String endStop;
  final int totalStops;
  final bool isActive;
  final int activeBusesCount;
  final DateTime createdAt;
  final List<String> intermediateStops;
  final bool isDemoData;

  const RouteModel({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.mode,
    required this.startStop,
    required this.endStop,
    required this.totalStops,
    required this.isActive,
    required this.activeBusesCount,
    required this.createdAt,
    this.intermediateStops = const [],
    this.isDemoData = false,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json, {bool isDemo = false}) {
    DateTime parsedDate;
    try {
      parsedDate = json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now().toUtc();
    } catch (_) {
      parsedDate = DateTime.now().toUtc();
    }

    final stopsList = <String>[];
    if (json['stops'] != null && json['stops'] is List) {
      for (final s in json['stops']) {
        if (s is Map && s['name'] != null) {
          stopsList.add(s['name'] as String);
        } else if (s is String) {
          stopsList.add(s);
        }
      }
    }

    return RouteModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? 'Transit Corridor',
      description: json['description'] as String?,
      mode: json['mode'] as String? ?? 'bus',
      startStop: json['start_stop'] as String? ?? 'Origin Terminal',
      endStop: json['end_stop'] as String? ?? 'Destination Station',
      totalStops: (json['total_stops'] as num?)?.toInt() ?? 10,
      isActive: json['is_active'] as bool? ?? true,
      activeBusesCount: (json['active_buses_count'] as num?)?.toInt() ?? 0,
      createdAt: parsedDate,
      intermediateStops: stopsList,
      isDemoData: isDemo,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'description': description,
      'mode': mode,
      'start_stop': startStop,
      'end_stop': endStop,
      'total_stops': totalStops,
      'is_active': isActive,
      'active_buses_count': activeBusesCount,
      'created_at': createdAt.toIso8601String(),
      'stops': intermediateStops,
    };
  }
}
