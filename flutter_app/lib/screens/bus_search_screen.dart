import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Screen 5: Trip Planner & Multi-Modal Route Discovery (/routes)
/// Implements Origin ⇄ Destination routing (Majestic ⇄ Electronic City),
/// multi-modal comparison pathways (Express vs Metro vs Surface Ordinary),
/// and direct seat reservation links.
class BusSearchScreen extends ConsumerStatefulWidget {
  const BusSearchScreen({super.key});

  @override
  ConsumerState<BusSearchScreen> createState() => _BusSearchScreenState();
}

class _BusSearchScreenState extends ConsumerState<BusSearchScreen> {
  String _origin = 'Majestic Bus Station (KBS)';
  String _destination = 'Electronic City Phase 1 (Wipro Gate)';
  String _activeFilter = 'ALL'; // ALL, EXPRESS, METRO, SURFACE

  final List<Map<String, dynamic>> _pathways = [
    {
      'id': 'PATHWAY_A',
      'title': 'Pathway A: Route Riot Express (BETL Flyover)',
      'badge': 'RECOMMENDED',
      'badgeColor': AppTheme.statusAvailable,
      'routeCode': '356-C',
      'busId': 'BUS_356C_VAJRA',
      'time': '38 mins',
      'fare': '₹45',
      'crowdStatus': '42% Load (Guaranteed Seating)',
      'crowdColor': AppTheme.statusAvailable,
      'speed': '48 km/h',
      'transfers': '0 Transfers (Direct Express)',
      'corridor': 'Majestic → BETL Elevated Flyover → Electronic City Toll',
      'isExpress': true,
      'isMetro': false,
    },
    {
      'id': 'PATHWAY_B',
      'title': 'Pathway B: Namma Metro Green Line + Feeder',
      'badge': 'METRO COMBO',
      'badgeColor': AppTheme.brandSecondary,
      'routeCode': 'METRO-G + F3',
      'busId': 'METRO_FEEDER_F3',
      'time': '46 mins',
      'fare': '₹55',
      'crowdStatus': '68% Moderate (Standing room)',
      'crowdColor': AppTheme.statusModerate,
      'speed': '35 km/h',
      'transfers': '1 Transfer (Silk Board Station)',
      'corridor': 'Majestic Metro → Silk Board → Feeder Bus F3 to E-City',
      'isExpress': false,
      'isMetro': true,
    },
    {
      'id': 'PATHWAY_C',
      'title': 'Pathway C: Surface Ordinary Lines (Hosur Rd)',
      'badge': 'AVOID CHOKE',
      'badgeColor': AppTheme.statusCrush,
      'routeCode': '356-CW',
      'busId': 'BUS_356CW_SARIGE',
      'time': '58 mins (+18m gridlock)',
      'fare': '₹25',
      'crowdStatus': '94% Crush Load (0 Seats)',
      'crowdColor': AppTheme.statusCrush,
      'speed': '6 km/h',
      'transfers': '0 Transfers (Surface Sarige)',
      'corridor': 'Majestic → Shanthi Nagar → Central Silk Board Surface',
      'isExpress': false,
      'isMetro': false,
    },
  ];

  void _swapLocations() {
    setState(() {
      final temp = _origin;
      _origin = _destination;
      _destination = temp;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.surfaceCard,
        content: Text(
          'Routing updated: $_origin ⇄ $_destination',
          style: GoogleFonts.spaceGrotesk(color: AppTheme.brandPrimary),
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isKannada = ref.watch(kannadaModeProvider);

    final filteredPathways = _pathways.where((p) {
      if (_activeFilter == 'EXPRESS') return p['isExpress'] == true;
      if (_activeFilter == 'METRO') return p['isMetro'] == true;
      if (_activeFilter == 'SURFACE') return p['isExpress'] == false && p['isMetro'] == false;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada ? 'ಪ್ರಯಾಣ ಯೋಜಕ • ಮಾರ್ಗ ಹುಡುಕಾಟ' : 'Trip Planner & Multi-Modal Pathways',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Origin ⇄ Destination Routing Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderContrast),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  children: [
                    // Origin Input
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: AppTheme.statusAvailable,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isKannada ? 'ಪ್ರಾರಂಭಿಕ ನಿಲ್ದಾಣ (ಮೂಲ)' : 'ORIGIN TERMINAL',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textMuted,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Text(
                                _origin,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Divider & Swap Button
                    Row(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(left: 4),
                          width: 2,
                          height: 24,
                          color: AppTheme.borderSubtle,
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: _swapLocations,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceContainer,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.borderContrast),
                            ),
                            child: const Icon(
                              Icons.swap_vert_rounded,
                              size: 20,
                              color: AppTheme.brandPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Destination Input
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: AppTheme.brandPrimary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isKannada ? 'ಗಮ್ಯಸ್ಥಾನ' : 'DESTINATION',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textMuted,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Text(
                                _destination,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Filter Chips Rail
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterPill('ALL', 'All Pathways'),
                    const SizedBox(width: 8),
                    _buildFilterPill('EXPRESS', 'Flyover Express'),
                    const SizedBox(width: 8),
                    _buildFilterPill('METRO', 'Metro Combo'),
                    const SizedBox(width: 8),
                    _buildFilterPill('SURFACE', 'Surface Ordinary'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Section Heading: Multi-Modal Pathways
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKannada ? 'ಲಭ್ಯವಿರುವ ಪ್ರಯಾಣ ಮಾರ್ಗಗಳು' : 'Available Transit Pathways',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    '${filteredPathways.length} ROUTES',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.brandCyan,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Pathway Cards
              ...filteredPathways.map((p) {
                final isRecommended = p['id'] == 'PATHWAY_A';
                final badgeColor = p['badgeColor'] as Color;
                final crowdColor = p['crowdColor'] as Color;

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isRecommended ? AppTheme.brandPrimary : AppTheme.borderSubtle,
                      width: isRecommended ? 1.6 : 1,
                    ),
                    boxShadow: isRecommended ? AppTheme.amberGlow : AppTheme.cardShadow,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                p['badge'] as String,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                Text(
                                  p['time'] as String,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: isRecommended ? AppTheme.brandPrimary : AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  p['fare'] as String,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Title & Line
                        Text(
                          p['title'] as String,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p['corridor'] as String,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Metrics Pill Row
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceDim,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: crowdColor, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    p['crowdStatus'] as String,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: crowdColor,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                p['transfers'] as String,
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Working Action Button
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  if (p['busId'] == 'BUS_356C_VAJRA') {
                                    context.push('/cabin/${p['busId']}');
                                  } else {
                                    context.push('/redirection');
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isRecommended ? AppTheme.brandPrimary : AppTheme.surfaceHigh,
                                  foregroundColor: isRecommended ? AppTheme.textInverse : AppTheme.textPrimary,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                child: Text(
                                  isRecommended ? 'Select & Reserve Seat' : 'Inspect Pathway',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill(String key, String label) {
    final isSelected = key == _activeFilter;
    return InkWell(
      onTap: () {
        setState(() {
          _activeFilter = key;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.brandPrimary.withValues(alpha: 0.15) : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.brandPrimary : AppTheme.borderContrast,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppTheme.brandPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
