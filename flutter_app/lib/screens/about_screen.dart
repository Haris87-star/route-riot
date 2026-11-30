import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';

/// Screen 11: About Route Riot & Civic Transit Architecture
/// Deep dive into the architectural subsystems: Dual-beam 940nm ToF sensors,
/// 6-year BMTC machine learning, and 100% Free Public Transit Policy.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      appBar: AppBar(
        title: Text(
          isKannada ? 'ರೂಟ್ ರಯಟ್ ಬಗ್ಗೆ' : 'About Route Riot',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header Logo & Mission
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.brandPrimary, width: 2),
                  boxShadow: AppTheme.amberGlow,
                ),
                child: const Icon(
                  Icons.alt_route_rounded,
                  color: AppTheme.brandPrimary,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'ROUTE RIOT',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            Center(
              child: Text(
                'ರೂಟ್ ರಯಟ್ • Beat the Crowd. Own Your Route.',
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.brandSecondary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'CIVIC TRANSIT TELEMETRY SUITE • v1.1.0',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.brandCyan,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Section 1: Civic Mission & Redirection
            _buildInfoCard(
              title: 'CIVIC TRANSIT MISSION',
              content:
                  'Route Riot is an intelligent public transportation platform built for Bengaluru Metropolitan Transport Corporation (BMTC). '
                  'The system solves bottleneck crush loads along high-density tech corridors (Central Silk Board, Hosur Road, Outer Ring Road) '
                  'by dynamically redirecting commuters from crawling surface buses (356-CW Sarige, >90% load) to underutilized elevated lines (356-C Vajra Express via BETL Flyover, ~40% load, 32 open seats).',
              icon: Icons.alt_route_rounded,
              accentColor: AppTheme.brandPrimary,
            ),
            const SizedBox(height: 14),

            // Section 2: Dual-Beam ToF Sensor Architecture
            _buildInfoCard(
              title: '940nm VCSEL ToF EDGE TELEMETRY',
              content:
                  'Dual-beam 940nm Time-of-Flight (ToF) overhead optical passenger counters (APC) are mounted at bus doors with 99.1% headcount accuracy. '
                  'Inflow/outflow sequence verification (Δt: +48ms) and 10-frame debounce gates eliminate doorway hesitation and sensor noise without permanently storing passenger facial data.',
              icon: Icons.sensors_rounded,
              accentColor: AppTheme.brandCyan,
            ),
            const SizedBox(height: 14),

            // Section 3: Machine Learning Engine
            _buildInfoCard(
              title: '6-YEAR BMTC MACHINE LEARNING',
              content:
                  'Trained on 6 years of historical BMTC ridership and ETM ticketing records (2018–2023, 21,997 operational records). '
                  'The champion XGBoost model forecasts corridor passenger demand and projects multi-hour occupancy curves with 15.49% holdout MAPE, adapting dynamically to diurnal peaks and weekend reductions.',
              icon: Icons.insights_rounded,
              accentColor: AppTheme.statusModerate,
            ),
            const SizedBox(height: 14),

            // Section 4: 100% Free Civic Access
            _buildInfoCard(
              title: '100% FREE COMMUTER ACCESS',
              content:
                  'Route Riot operates on a foundational civic mobility guarantee: public transit intelligence belongs to every citizen. '
                  'Zero passenger subscriptions, zero paywalls, and zero monetized features—ever.',
              icon: Icons.verified_user_rounded,
              accentColor: AppTheme.statusAvailable,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required String content,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: accentColor,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: GoogleFonts.dmSans(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
