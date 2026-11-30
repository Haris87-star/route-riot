import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/app_theme.dart';
import '../models/bus_status_model.dart';
import '../providers/transit_provider.dart';

class SavedRouteItem {
  final String routeCode;
  final String origin;
  final String destination;
  final String originKn;
  final String destinationKn;
  final String frequency;
  final int baseOccupancy;

  const SavedRouteItem({
    required this.routeCode,
    required this.origin,
    required this.destination,
    required this.originKn,
    required this.destinationKn,
    required this.frequency,
    required this.baseOccupancy,
  });

  Map<String, dynamic> toJson() => {
        'routeCode': routeCode,
        'origin': origin,
        'destination': destination,
        'originKn': originKn,
        'destinationKn': destinationKn,
        'frequency': frequency,
        'baseOccupancy': baseOccupancy,
      };

  factory SavedRouteItem.fromJson(Map<String, dynamic> json) => SavedRouteItem(
        routeCode: json['routeCode'] ?? '',
        origin: json['origin'] ?? '',
        destination: json['destination'] ?? '',
        originKn: json['originKn'] ?? '',
        destinationKn: json['destinationKn'] ?? '',
        frequency: json['frequency'] ?? 'Every 10 mins',
        baseOccupancy: json['baseOccupancy'] ?? 45,
      );
}

final defaultSavedRoutes = [
  const SavedRouteItem(
    routeCode: '356-C',
    origin: 'Kempegowda Bus Station (Majestic)',
    destination: 'Electronic City Wipro Gate',
    originKn: 'ಕೆಂಪೇಗೌಡ ಬಸ್ ನಿಲ್ದಾಣ (ಮೆಜೆಸ್ಟಿಕ್)',
    destinationKn: 'ಎಲೆಕ್ಟ್ರಾನಿಕ್ ಸಿಟಿ ವಿಪ್ರೋ ಗೇಟ್',
    frequency: 'Every 8 mins',
    baseOccupancy: 42,
  ),
  const SavedRouteItem(
    routeCode: '500-D',
    origin: 'Silk Board Junction',
    destination: 'Hebbal TTMC via Marathahalli',
    originKn: 'ಸಿಲ್ಕ್ ಬೋರ್ಡ್ ಜಂಕ್ಷನ್',
    destinationKn: 'ಹೆಬ್ಬಾಳ ಟಿಟಿಎಂಸಿ ಮಾರತ್‌ಹಳ್ಳಿ ಮೂಲಕ',
    frequency: 'Every 5 mins',
    baseOccupancy: 76,
  ),
  const SavedRouteItem(
    routeCode: '335-E',
    origin: 'Kempegowda Bus Station',
    destination: 'Kadugodi / ITPL Whitefield',
    originKn: 'ಕೆಂಪೇಗೌಡ ಬಸ್ ನಿಲ್ದಾಣ',
    destinationKn: 'ಕಾಡುಗೋಡಿ / ಐಟಿಪಿಎಲ್ ವೈಟ್‌ಫೀಲ್ಡ್',
    frequency: 'Every 12 mins',
    baseOccupancy: 58,
  ),
  const SavedRouteItem(
    routeCode: 'G-2',
    origin: 'Brigade Road Junction',
    destination: 'Sarjapur Wipro Campus',
    originKn: 'ಬ್ರಿಗೇಡ್ ರಸ್ತೆ ಜಂಕ್ಷನ್',
    destinationKn: 'ಸರ್ಜಾಪುರ ವಿಪ್ರೋ ಕ್ಯಾಂಪಸ್',
    frequency: 'Every 15 mins',
    baseOccupancy: 38,
  ),
];

class SavedRoutesNotifier extends StateNotifier<List<SavedRouteItem>> {
  static const _storageKey = 'route_riot_saved_routes_list_v1';

  SavedRoutesNotifier() : super(defaultSavedRoutes) {
    _loadFromStorage();
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_storageKey);
      if (data != null && data.isNotEmpty) {
        final List<dynamic> list = jsonDecode(data);
        final loaded = list.map((e) => SavedRouteItem.fromJson(e)).toList();
        if (loaded.isNotEmpty) {
          state = loaded;
        }
      }
    } catch (_) {}
  }

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(state.map((e) => e.toJson()).toList());
      await prefs.setString(_storageKey, data);
    } catch (_) {}
  }

  void toggleRoute(SavedRouteItem item) {
    if (state.any((r) => r.routeCode == item.routeCode)) {
      state = state.where((r) => r.routeCode != item.routeCode).toList();
    } else {
      state = [...state, item];
    }
    _saveToStorage();
  }

  void removeRoute(String routeCode) {
    state = state.where((r) => r.routeCode != routeCode).toList();
    _saveToStorage();
  }

  bool isSaved(String routeCode) {
    return state.any((r) => r.routeCode == routeCode);
  }
}

final savedRoutesNotifierProvider =
    StateNotifierProvider<SavedRoutesNotifier, List<SavedRouteItem>>((ref) {
  return SavedRoutesNotifier();
});

class SavedRoutesScreen extends ConsumerStatefulWidget {
  const SavedRoutesScreen({super.key});

  @override
  ConsumerState<SavedRoutesScreen> createState() => _SavedRoutesScreenState();
}

class _SavedRoutesScreenState extends ConsumerState<SavedRoutesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);
    final savedRoutes = ref.watch(savedRoutesNotifierProvider);
    final isOnlineAsync = ref.watch(backendHealthProvider);
    final fleetAsync = ref.watch(fleetStatusProvider);

    final filtered = savedRoutes.where((r) {
      if (_filter.isEmpty) return true;
      final q = _filter.toLowerCase();
      return r.routeCode.toLowerCase().contains(q) ||
          r.origin.toLowerCase().contains(q) ||
          r.destination.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        backgroundColor: AppTheme.voidCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isKannada ? 'ಉಳಿಸಿದ ಮಾರ್ಗಗಳು' : 'Saved Routes',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, color: Color(0xFF00A896)),
            tooltip: isKannada ? 'ಹೊಸ ಮಾರ್ಗ ಸೇರಿಸಿ' : 'Add Route',
            onPressed: () => context.go('/routes'),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSubtle),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            children: [
              // Header description
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00A896).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bookmark_added_rounded,
                        color: Color(0xFF00A896),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isKannada
                                ? 'ದೈನಂದಿನ ಪ್ರಯಾಣ ಕಾರಿಡಾರ್‌ಗಳು'
                                : 'Daily Commute Corridors',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isKannada
                                ? 'ಲೈವ್ ಜನಸಂದಣಿ ಮತ್ತು ಮುಂದಿನ ಬಸ್ ನಿರ್ಗಮನವನ್ನು ತ್ವರಿತವಾಗಿ ವೀಕ್ಷಿಸಿ'
                                : 'Quick access to live crowd occupancy and next departures',
                            style: GoogleFonts.dmSans(
                              fontSize: 12.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Search/Filter Bar
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _filter = v),
                decoration: InputDecoration(
                  hintText: isKannada
                      ? 'ಉಳಿಸಿದ ಮಾರ್ಗಗಳಲ್ಲಿ ಹುಡುಕಿ...'
                      : 'Search saved corridors...',
                  hintStyle: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded,
                      size: 20, color: AppTheme.textMuted),
                  suffixIcon: _filter.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _filter = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppTheme.surfaceCard,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF00A896), width: 1.5),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              if (filtered.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  alignment: Alignment.center,
                  child: Column(
                    children: [
                      Icon(Icons.bookmark_border_rounded,
                          size: 48, color: AppTheme.textMuted.withValues(alpha: 0.5)),
                      const SizedBox(height: 12),
                      Text(
                        isKannada
                            ? 'ಯಾವುದೇ ಉಳಿಸಿದ ಮಾರ್ಗಗಳಿಲ್ಲ'
                            : 'No Saved Routes Found',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isKannada
                            ? 'ಮಾರ್ಗಗಳ ಪುಟದಿಂದ ನಿಮ್ಮ ಮೆಚ್ಚಿನ ಕಾರಿಡಾರ್‌ಗಳನ್ನು ಸೇರಿಸಿ'
                            : 'Bookmark your frequent transit corridors from the Routes screen',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => context.go('/routes'),
                        icon: const Icon(Icons.search_rounded, size: 18),
                        label: Text(isKannada ? 'ಮಾರ್ಗಗಳನ್ನು ಹುಡುಕಿ' : 'Find Routes'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF132C3B),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((route) {
                  return _buildRouteCard(
                    context: context,
                    route: route,
                    isKannada: isKannada,
                    isOnline: isOnlineAsync.valueOrNull ?? false,
                    fleet: fleetAsync.valueOrNull ?? const <BusStatusModel>[],
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteCard({
    required BuildContext context,
    required SavedRouteItem route,
    required bool isKannada,
    required bool isOnline,
    required List<BusStatusModel> fleet,
  }) {
    // Check if live fleet matches this route code
    final normalizedCode = route.routeCode.replaceAll('-', '').toUpperCase();
    BusStatusModel? matchingBus;
    for (final b in fleet) {
      final bCode = (b.routeCode ?? '').replaceAll('-', '').toUpperCase();
      if (bCode.isNotEmpty && (bCode.contains(normalizedCode) || normalizedCode.contains(bCode))) {
        matchingBus = b;
        break;
      }
    }

    final int occupancy = matchingBus != null
        ? matchingBus.occupancyPercentage.round()
        : route.baseOccupancy;

    final String statusState = matchingBus != null
        ? (matchingBus.hasLiveDetection
            ? 'LIVE YOLO'
            : (matchingBus.source.isNotEmpty ? matchingBus.source.toUpperCase() : (isOnline ? 'LIVE' : 'CACHED')))
        : (isOnline ? 'PREDICTED' : 'CACHED');

    Color crowdColor;
    String crowdLabel;
    if (occupancy < 50) {
      crowdColor = const Color(0xFF059669);
      crowdLabel = isKannada ? 'ಸೀಟು ಲಭ್ಯ' : 'Seats Available';
    } else if (occupancy <= 80) {
      crowdColor = const Color(0xFFD97706);
      crowdLabel = isKannada ? 'ಮಧ್ಯಮ ಜನಸಂದಣಿ' : 'Moderate Crowd';
    } else {
      crowdColor = const Color(0xFFDC2626);
      crowdLabel = isKannada ? 'ಹೆಚ್ಚು ಜನಸಂದಣಿ' : 'Crowded / Standing';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            context.push('/alternatives/${route.routeCode}');
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF132C3B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        route.routeCode,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: crowdColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: crowdColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$occupancy% · $crowdLabel',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: crowdColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        statusState,
                        style: GoogleFonts.dmSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.bookmark_remove_rounded,
                          size: 20, color: Color(0xFFDC2626)),
                      tooltip: isKannada ? 'ತೆಗೆದುಹಾಕಿ' : 'Remove Route',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        ref
                            .read(savedRoutesNotifierProvider.notifier)
                            .removeRoute(route.routeCode);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        const Icon(Icons.trip_origin_rounded,
                            size: 14, color: Color(0xFF00A896)),
                        Container(
                          width: 2,
                          height: 18,
                          color: AppTheme.borderContrast,
                        ),
                        const Icon(Icons.location_on_rounded,
                            size: 14, color: Color(0xFF132C3B)),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isKannada ? route.originKn : route.origin,
                            style: GoogleFonts.dmSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isKannada ? route.destinationKn : route.destination,
                            style: GoogleFonts.dmSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppTheme.borderSubtle),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.access_time_rounded,
                            size: 14, color: AppTheme.textMuted),
                        const SizedBox(width: 5),
                        Text(
                          route.frequency,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          isKannada ? 'ಕಾರಿಡಾರ್ ಆಯ್ಕೆಗಳು' : 'Corridor Options',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF00A896),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded,
                            size: 14, color: Color(0xFF00A896)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
