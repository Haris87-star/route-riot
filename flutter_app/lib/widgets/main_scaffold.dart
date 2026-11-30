import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import '../providers/transit_provider.dart';
import '../screens/bus_stops_directory_screen.dart';
import '../services/location_service.dart';
import '../core/auth/auth_provider.dart';
import '../screens/auth_screens.dart';

/// Clean, minimal passenger navigation shell
class MainScaffold extends ConsumerWidget {
  final Widget child;
  final int selectedIndex;

  const MainScaffold({
    super.key,
    required this.child,
    required this.selectedIndex,
  });

  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/routes');
        break;
      case 2:
        context.go('/radar');
        break;
      case 3:
        context.go('/saved');
        break;
      case 4:
        context.go('/settings');
        break;
    }
  }

  int _calculateActiveIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/home')) {
      return 0;
    }
    if (location.startsWith('/routes') || location.startsWith('/search')) {
      return 1;
    }
    if (location.startsWith('/radar')) {
      return 2;
    }
    if (location.startsWith('/saved')) {
      return 3;
    }
    if (location.startsWith('/settings')) {
      return 4;
    }
    return selectedIndex.clamp(0, 4);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKannada = ref.watch(kannadaModeProvider);
    final isOnlineAsync = ref.watch(backendHealthProvider);
    final isOffline = ref.watch(isOfflineProvider);
    final lastSyncTime = ref.watch(lastSyncTimeProvider);
    ref.watch(autoReconnectionProvider);
    final activeIndex = _calculateActiveIndex(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;

    Widget offlineBanner = (isOffline || (isOnlineAsync.hasValue && !isOnlineAsync.value!))
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFFFFF3CD),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, size: 16, color: Color(0xFF856404)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isKannada
                        ? 'ಆಫ್‌ಲೈನ್ ಮೋಡ್ · ಕೊನೆಯ ಸಿಂಕ್ ಮಾಹಿತಿ (${lastSyncTime != null ? "${lastSyncTime.hour}:${lastSyncTime.minute.toString().padLeft(2, '0')}" : "ಸ್ಥಳೀಯ ಸಂಗ್ರಹ"})'
                        : 'Offline Mode · Showing Cached Data (${lastSyncTime != null ? "${lastSyncTime.hour}:${lastSyncTime.minute.toString().padLeft(2, '0')}" : "Local Cache"})',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF856404),
                    ),
                  ),
                ),
                InkWell(
                  onTap: () {
                    ref.invalidate(backendHealthProvider);
                    ref.invalidate(fleetStatusProvider);
                    ref.invalidate(routesProvider);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      isKannada ? 'ಮರುಪ್ರಯತ್ನಿಸಿ' : 'Retry',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF856404),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppTheme.voidCanvas,
        body: Row(
          children: [
            // Responsive Desktop Sidebar
            Container(
              width: 240,
              decoration: const BoxDecoration(
                color: Color(0xFF132C3B),
                border: Border(right: BorderSide(color: AppTheme.borderSubtle)),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00A896),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.directions_bus_rounded, color: Colors.white, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                isKannada ? 'ರೂಟ್ ರಯಟ್' : 'Route Riot',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isKannada ? 'ಸ್ಮಾರ್ಟ್ ಸಾರಿಗೆ ಜಾಲ' : 'Smart Transit Network',
                            style: GoogleFonts.dmSans(fontSize: 12, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 12),
                    _desktopNavItem(
                      icon: Icons.dashboard_outlined,
                      activeIcon: Icons.dashboard_rounded,
                      label: isKannada ? 'ಮುಖಪುಟ' : 'Dashboard',
                      isSelected: activeIndex == 0,
                      onTap: () => context.go('/home'),
                    ),
                    _desktopNavItem(
                      icon: Icons.directions_bus_outlined,
                      activeIcon: Icons.directions_bus_rounded,
                      label: isKannada ? 'ಮಾರ್ಗಗಳು' : 'Routes & Search',
                      isSelected: activeIndex == 1,
                      onTap: () => context.go('/routes'),
                    ),
                    _desktopNavItem(
                      icon: Icons.map_outlined,
                      activeIcon: Icons.map_rounded,
                      label: isKannada ? 'ಲೈವ್ ನಕ್ಷೆ' : 'Live Map',
                      isSelected: activeIndex == 2,
                      onTap: () => context.go('/radar'),
                    ),
                    _desktopNavItem(
                      icon: Icons.bookmark_border_rounded,
                      activeIcon: Icons.bookmark_rounded,
                      label: isKannada ? 'ಉಳಿಸಿದ ಮಾರ್ಗಗಳು' : 'Saved Routes',
                      isSelected: activeIndex == 3,
                      onTap: () => context.go('/saved'),
                    ),
                    _desktopNavItem(
                      icon: Icons.place_outlined,
                      activeIcon: Icons.place_rounded,
                      label: isKannada ? 'ಎಲ್ಲಾ ನಿಲ್ದಾಣಗಳು' : 'Stop Directory',
                      isSelected: false,
                      onTap: () => context.push('/stops'),
                    ),
                    _desktopNavItem(
                      icon: Icons.settings_outlined,
                      activeIcon: Icons.settings_rounded,
                      label: isKannada ? 'ಸೆಟ್ಟಿಂಗ್ಸ್' : 'Settings',
                      isSelected: activeIndex == 4,
                      onTap: () => context.go('/settings'),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isOnlineAsync.maybeWhen(
                                      data: (ok) => ok ? const Color(0xFF00A896) : const Color(0xFFFFB703),
                                      orElse: () => Colors.white38,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isOnlineAsync.maybeWhen(
                                    data: (ok) => ok ? 'Online' : 'Offline',
                                    orElse: () => 'Connecting',
                                  ),
                                  style: GoogleFonts.dmSans(fontSize: 12, color: Colors.white),
                                ),
                              ],
                            ),
                            InkWell(
                              onTap: () => ref.read(kannadaModeProvider.notifier).state = !isKannada,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00A896),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isKannada ? 'EN' : 'ಕನ್ನಡ',
                                  style: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Constrained Desktop Content Canvas
            Expanded(
              child: Column(
                children: [
                  offlineBanner,
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Mobile Layout
    return Scaffold(
      backgroundColor: AppTheme.voidCanvas,
      drawer: _buildSimpleDrawer(context, isKannada, ref),
      appBar: AppBar(
        backgroundColor: AppTheme.voidCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSubtle),
        ),
        leading: Builder(
          builder: (scaffoldContext) => IconButton(
            icon: const Icon(Icons.menu_rounded,
                color: AppTheme.textPrimary, size: 22),
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
          ),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isKannada ? 'ರೂಟ್ ರಯಟ್' : 'Route Riot',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isOnlineAsync.maybeWhen(
                      data: (ok) => ok
                          ? AppTheme.statusAvailable
                          : AppTheme.statusModerate,
                      orElse: () => AppTheme.brandPrimary,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isOnlineAsync.maybeWhen(
                    data: (ok) => ok
                        ? (isKannada ? 'ಬೆಂಗಳೂರು · ಲೈವ್' : 'Bengaluru · Live')
                        : (isKannada ? 'ಆಫ್‌ಲೈನ್‌' : 'Offline'),
                    orElse: () => isKannada ? 'ಬೆಂಗಳೂರು' : 'Bengaluru',
                  ),
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(kannadaModeProvider.notifier).state = !isKannada;
            },
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.brandPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 34),
            ),
            child: Text(
              isKannada ? 'EN' : 'ಕನ್ನಡ',
              style:
                  GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined,
                size: 20, color: AppTheme.textSecondary),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined,
                size: 22, color: AppTheme.brandPrimary),
            tooltip: isKannada ? 'ಪ್ರೊಫೈಲ್ ಮತ್ತು ಲಾಗ್ ಔಟ್' : 'Profile & Logout',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => UserProfileDialog(
                  onLogoutCompleted: () => context.go('/login'),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          offlineBanner,
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: activeIndex,
        onDestinationSelected: (v) => _onItemTapped(v, context),
        backgroundColor: const Color(0xfff5f6f2),
        indicatorColor: const Color(0xff132c3b).withValues(alpha: 0.12),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: isKannada ? 'ಮುಖಪುಟ' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.directions_bus_outlined),
            selectedIcon: const Icon(Icons.directions_bus_rounded),
            label: isKannada ? 'ಮಾರ್ಗಗಳು' : 'Find Bus',
          ),
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            selectedIcon: const Icon(Icons.map_rounded),
            label: isKannada ? 'ನಕ್ಷೆ' : 'Live Map',
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmark_border_rounded),
            selectedIcon: const Icon(Icons.bookmark_rounded),
            label: isKannada ? 'ಉಳಿಸಿದವು' : 'Saved',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: isKannada ? 'ಸೆಟ್ಟಿಂಗ್ಸ್' : 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _desktopNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white.withValues(alpha: 0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(isSelected ? activeIcon : icon,
                    size: 19,
                    color: isSelected ? const Color(0xFF00A896) : Colors.white70),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: GoogleFonts.dmSans(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? Colors.white : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSimpleDrawer(
    BuildContext context,
    bool isKannada,
    WidgetRef ref,
  ) {
    final totalStops = BengaluruStopsRegistry.totalCount;
    return Drawer(
      backgroundColor: AppTheme.voidCanvas,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isKannada ? 'ರೂಟ್ ರಯಟ್' : 'Route Riot',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isKannada
                        ? 'ಬೆಂಗಳೂರು ಬಸ್ಸುಗಳು · $totalStops ನಿಲ್ದಾಣಗಳು'
                        : 'Bengaluru buses · $totalStops stops',
                    style: GoogleFonts.dmSans(
                        fontSize: 13, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            const Divider(color: AppTheme.borderSubtle),
            _drawerTile(
              icon: Icons.home_outlined,
              title: isKannada ? 'ಮುಖಪುಟ' : 'Home',
              subtitle: isKannada
                  ? 'ಹತ್ತಿರದ ನಿಲ್ದಾಣ ಮತ್ತು ಲೈವ್ ಬಸ್ಸುಗಳು'
                  : 'Nearest stop and live buses',
              onTap: () {
                Navigator.pop(context);
                context.go('/home');
              },
            ),
            _drawerTile(
              icon: Icons.map_outlined,
              title: isKannada ? 'ನಕ್ಷೆ' : 'Live map',
              subtitle: isKannada
                  ? 'ಬೆಂಗಳೂರಿನ ಯಾವುದೇ ನಿಲ್ದಾಣವನ್ನು ಟ್ಯಾಪ್ ಮಾಡಿ'
                  : 'Tap any bus stop in Bengaluru',
              onTap: () {
                Navigator.pop(context);
                context.go('/radar');
              },
            ),
            _drawerTile(
              icon: Icons.place_outlined,
              title: isKannada ? 'ಎಲ್ಲಾ ಬಸ್ ನಿಲ್ದಾಣಗಳು' : 'All bus stops',
              subtitle: isKannada
                  ? 'ಎಲ್ಲಾ $totalStops ಬೆಂಗಳೂರು ನಿಲ್ದಾಣಗಳನ್ನು ಹುಡುಕಿ'
                  : 'Search all $totalStops Bengaluru stops',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const BusStopsDirectoryScreen()),
                );
              },
            ),
            _drawerTile(
              icon: Icons.directions_bus_outlined,
              title: isKannada ? 'ಮಾರ್ಗ ಯೋಜಕ' : 'Plan a trip',
              subtitle: isKannada
                  ? 'ನಿಲ್ದಾಣಗಳ ನಡುವೆ ಮಾರ್ಗಗಳನ್ನು ಹುಡುಕಿ'
                  : 'Find routes between stops',
              onTap: () {
                Navigator.pop(context);
                context.go('/routes');
              },
            ),
            _drawerTile(
              icon: Icons.schedule_rounded,
              title: isKannada ? 'ಜನಸಂದಣಿ ಮುನ್ಸೂಚನೆ' : 'Crowd forecast',
              subtitle: isKannada
                  ? 'ನಿರೀಕ್ಷಿತ ಜನಸಂದಣಿಯ ಮಟ್ಟವನ್ನು ಪರಿಶೀಲಿಸಿ'
                  : 'Check expected crowd levels',
              onTap: () {
                Navigator.pop(context);
                context.push('/prediction');
              },
            ),
            _drawerTile(
              icon: Icons.bookmark_border_rounded,
              title: isKannada ? 'ಉಳಿಸಿದ ಮಾರ್ಗಗಳು' : 'Saved routes',
              subtitle: isKannada
                  ? 'ದೈನಂದಿನ ಪ್ರಯಾಣ ಕಾರಿಡಾರ್‌ಗಳು'
                  : 'Daily commute corridors',
              onTap: () {
                Navigator.pop(context);
                context.go('/saved');
              },
            ),
            const Divider(color: AppTheme.borderSubtle),
            _drawerTile(
              icon: Icons.settings_outlined,
              title: isKannada ? 'ಸೆಟ್ಟಿಂಗ್ಸ್' : 'Settings',
              subtitle: isKannada
                  ? 'ಸರ್ವರ್ ವಿಳಾಸ ಮತ್ತು ನಕ್ಷೆ ಶೈಲಿ'
                  : 'Server address and map style',
              onTap: () {
                Navigator.pop(context);
                context.push('/settings');
              },
            ),
            _drawerTile(
              icon: Icons.info_outline_rounded,
              title: isKannada ? 'ಮಾಹಿತಿ' : 'About',
              subtitle:
                  isKannada ? 'ರೂಟ್ ರಯಟ್ ಬಗ್ಗೆ ಮಾಹಿತಿ' : 'About Route Riot',
              onTap: () {
                Navigator.pop(context);
                context.push('/about');
              },
            ),
            const Divider(color: AppTheme.borderSubtle),
            _drawerTile(
              icon: Icons.logout_rounded,
              title: isKannada ? 'ಲಾಗ್ ಔಟ್' : 'Sign Out',
              subtitle: isKannada ? 'ಖಾತೆಯಿಂದ ನಿರ್ಗಮಿಸಿ' : 'Revoke session and sign out',
              onTap: () async {
                Navigator.pop(context);
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) {
                  context.go('/login');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(icon, size: 22, color: AppTheme.brandPrimary),
      title: Text(
        title,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.textMuted),
      ),
      onTap: onTap,
    );
  }
}
