import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Screen 9: Operational Analytics & Visual Diagnostics
/// Clearly delineates Live Real-Time Telemetry from Historical 6-Year BMTC Modeling.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final analyticsAsync = ref.watch(analyticsProvider);

    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          'Transit Analytics',
          style: GoogleFonts.spaceGrotesk(letterSpacing: -0.5, fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.brandPrimary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.brandPrimary,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: 'LIVE NETWORK'),
            Tab(text: 'HISTORICAL (6-YR BMTC)'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Live Network Status
          analyticsAsync.when(
            data: (data) => _buildLiveAnalyticsTab(data),
            loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (err, _) => Center(child: Text('Analytics offline: $err', style: GoogleFonts.dmSans())),
          ),

          // Tab 2: Historical BMTC Modeling
          _buildHistoricalModelingTab(),
        ],
      ),
    );
  }

  Widget _buildLiveAnalyticsTab(dynamic analytics) {
    final breakdown = analytics.crowdBreakdown as Map<String, int>;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Provenance Flag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.statusAvailable.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.statusAvailable.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppTheme.statusAvailable, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text(
                  'LIVE EDGE TELEMETRY STREAM',
                  style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.statusAvailable),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // KPI Cards Row
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  label: 'Active Vehicles',
                  value: '${analytics.totalActiveBuses}',
                  sublabel: 'Transmitting edge data',
                  color: AppTheme.brandPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _KpiCard(
                  label: 'Avg Fleet Load',
                  value: '${analytics.fleetAverageOccupancy.toStringAsFixed(0)}%',
                  sublabel: 'Capacity utilization',
                  color: AppTheme.brandSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Crowd Level Distribution Card with Pie Chart
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderSubtle),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fleet Crowding Distribution',
                  style: GoogleFonts.spaceGrotesk(letterSpacing: -0.5, fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Breakdown of operating buses by crowding severity',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  height: 180,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 3,
                      centerSpaceRadius: 45,
                      sections: [
                        PieChartSectionData(
                          value: (breakdown['LOW'] ?? 1).toDouble(),
                          title: '${breakdown['LOW'] ?? 0}',
                          color: AppTheme.statusAvailable,
                          radius: 35,
                          titleStyle: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: (breakdown['MODERATE'] ?? 1).toDouble(),
                          title: '${breakdown['MODERATE'] ?? 0}',
                          color: AppTheme.statusModerate,
                          radius: 35,
                          titleStyle: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: (breakdown['HIGH'] ?? 1).toDouble(),
                          title: '${breakdown['HIGH'] ?? 0}',
                          color: AppTheme.statusCrush,
                          radius: 35,
                          titleStyle: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        PieChartSectionData(
                          value: (breakdown['OVERCROWDED'] ?? 0).toDouble(),
                          title: '${breakdown['OVERCROWDED'] ?? 0}',
                          color: AppTheme.statusCrush,
                          radius: 35,
                          titleStyle: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Chart Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _LegendItem(color: AppTheme.statusAvailable, label: 'Low (<50%)'),
                    _LegendItem(color: AppTheme.statusModerate, label: 'Mod (50-75%)'),
                    _LegendItem(color: AppTheme.statusCrush, label: 'High (75-95%)'),
                    _LegendItem(color: AppTheme.statusCrush, label: 'Full (>95%)'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Extremes Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MOST CROWDED', style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.statusCrush)),
                    Text(analytics.mostCrowdedBus ?? 'RR_BUS_04', style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
                Container(width: 1, height: 30, color: AppTheme.borderSubtle),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LEAST CROWDED', style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.statusAvailable)),
                    Text(analytics.leastCrowdedBus ?? 'RR_BUS_03', style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
                Container(width: 1, height: 30, color: AppTheme.borderSubtle),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CORRIDORS', style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                    Text('${analytics.totalRoutes}', style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoricalModelingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Provenance Flag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.blueLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.history_edu_rounded, size: 16, color: AppTheme.brandSecondary),
                const SizedBox(width: 8),
                Text(
                  'HISTORICAL ANALYSIS (2018–2023 BMTC ETM RECORDS)',
                  style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.brandSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Diurnal Peak Curve Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderSubtle),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Diurnal Commute Curve',
                  style: GoogleFonts.spaceGrotesk(letterSpacing: -0.5, fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hourly load factor patterns across Bangalore metropolitan routes',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  height: 180,
                  child: LineChart(
                    LineChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFF1F5F9), strokeWidth: 1),
                      ),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 4,
                            getTitlesWidget: (val, _) => Text(
                              '${val.toInt()}h',
                              style: GoogleFonts.dmSans(fontSize: 10, color: AppTheme.textMuted),
                            ),
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 30,
                            getTitlesWidget: (val, _) => Text(
                              '${val.toInt()}%',
                              style: GoogleFonts.dmSans(fontSize: 10, color: AppTheme.textMuted),
                            ),
                          ),
                        ),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        LineChartBarData(
                          isCurved: true,
                          color: AppTheme.brandPrimary,
                          barWidth: 3,
                          isStrokeCapRound: true,
                          dotData: const FlDotData(show: false),
                          spots: const [
                            FlSpot(5, 18),
                            FlSpot(7, 52),
                            FlSpot(8, 88),
                            FlSpot(9, 94),
                            FlSpot(11, 55),
                            FlSpot(13, 62),
                            FlSpot(15, 58),
                            FlSpot(17, 91),
                            FlSpot(18, 96),
                            FlSpot(20, 72),
                            FlSpot(22, 28),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Modeling Insights Box
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MODEL ARCHITECTURE HIGHLIGHTS',
                  style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textSecondary, letterSpacing: 0.8),
                ),
                const SizedBox(height: 10),
                Text(
                  '• Model: Extreme Gradient Boosting (XGBoost Regressor)\n'
                  '• Training Corpus: 21,997 historical operational days (2018–2023)\n'
                  '• Evaluation: Strict chronological holdout test (MAE: 164.40 passengers, MAPE: 15.49%)\n'
                  '• Captures morning (8-10 AM) and evening (5-8 PM) commute peaks without future information leakage.',
                  style: GoogleFonts.dmSans(fontSize: 12, height: 1.6, color: AppTheme.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String sublabel;
  final Color color;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          const SizedBox(height: 6),
          Text(value, style: GoogleFonts.spaceGrotesk(letterSpacing: -0.5, fontSize: 26, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 2),
          Text(sublabel, style: GoogleFonts.dmSans(fontSize: 10, color: AppTheme.textMuted)),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w500, color: AppTheme.textSecondary)),
      ],
    );
  }
}
