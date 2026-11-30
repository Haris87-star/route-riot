import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/auth/auth_provider.dart';
import '../core/auth/auth_api_client.dart';
import '../providers/transit_provider.dart';

// Live statistics provider for admin dashboard
final adminUserStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final authState = ref.watch(authProvider);
  final token = authState.accessToken;
  if (token == null) return {};
  return await authApiClient.getAdminUserStats(token);
});

// User search & list state
class UserSearchFilter {
  final String search;
  final String? appType;
  final String? status;
  final bool? isVerified;

  const UserSearchFilter({
    this.search = '',
    this.appType,
    this.status,
    this.isVerified,
  });

  UserSearchFilter copyWith({
    String? search,
    String? appType,
    String? status,
    bool? isVerified,
  }) {
    return UserSearchFilter(
      search: search ?? this.search,
      appType: appType,
      status: status,
      isVerified: isVerified,
    );
  }
}

final userFilterProvider = StateProvider.autoDispose<UserSearchFilter>((ref) {
  return const UserSearchFilter();
});

final adminUsersListProvider = FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final authState = ref.watch(authProvider);
  final token = authState.accessToken;
  final filter = ref.watch(userFilterProvider);
  if (token == null) return [];

  return await authApiClient.listUsers(
    token,
    search: filter.search.isNotEmpty ? filter.search : null,
    appType: filter.appType,
    status: filter.status,
    isVerified: filter.isVerified,
    limit: 50,
  );
});

class AdminUserManagementTab extends ConsumerStatefulWidget {
  const AdminUserManagementTab({super.key});

  @override
  ConsumerState<AdminUserManagementTab> createState() => _AdminUserManagementTabState();
}

class _AdminUserManagementTabState extends ConsumerState<AdminUserManagementTab> {
  final _searchController = TextEditingController();
  bool _exporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _exportCsv() async {
    final token = ref.read(authProvider).accessToken;
    final isKn = ref.read(kannadaModeProvider);
    if (token == null) return;

    setState(() => _exporting = true);
    try {
      final csvString = await authApiClient.exportUsersCsv(token);
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(isKn ? 'ಬಳಕೆದಾರರ CSV ರಫ್ತು ಯಶಸ್ವಿಯಾಗಿದೆ' : 'User Records Exported (CSV)'),
            content: SizedBox(
              width: 500,
              height: 300,
              child: SingleChildScrollView(
                child: SelectableText(
                  csvString,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isKn ? 'ಮುಚ್ಚಿ' : 'Close'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKn = ref.watch(kannadaModeProvider);
    final statsAsync = ref.watch(adminUserStatsProvider);
    final usersAsync = ref.watch(adminUsersListProvider);
    final filter = ref.watch(userFilterProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Title Bar & Action
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isKn ? 'ಬಳಕೆದಾರರ ನಿರ್ವಹಣೆ ಮತ್ತು ದೃಢೀಕರಣ' : 'USER MANAGEMENT & TELEMETRY',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: const Color(0xff132C3B),
                    ),
                  ),
                  Text(
                    isKn ? 'ಲೈವ್ ದತ್ತಸಂಚಯ ಆಧಾರಿತ ಬಳಕೆದಾರ ಅಂಕಿಅಂಶಗಳು' : 'Live database-derived user telemetry & session security',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xff64748b)),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(
                  tooltip: isKn ? 'ನವೀಕರಿಸಿ' : 'Refresh Telemetry',
                  icon: const Icon(Icons.refresh, size: 20, color: Color(0xff0F766E)),
                  onPressed: () {
                    ref.invalidate(adminUserStatsProvider);
                    ref.invalidate(adminUsersListProvider);
                  },
                ),
                ElevatedButton.icon(
                  onPressed: _exporting ? null : _exportCsv,
                  icon: const Icon(Icons.download, size: 16),
                  label: Text(isKn ? 'CSV ರಫ್ತು' : 'Export CSV'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff132C3B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Real Database Telemetry Stats Grid
        statsAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
          error: (err, _) => Container(
            padding: const EdgeInsets.all(12),
            color: Colors.red.shade50,
            child: Text('Error loading stats: $err', style: const TextStyle(color: Colors.red)),
          ),
          data: (stats) {
            final total = stats['total_users'] ?? 0;
            final verified = stats['verified_users'] ?? 0;
            final unverified = stats['unverified_users'] ?? 0;
            final activeSess = stats['active_sessions'] ?? 0;
            final commuter = stats['commuter_users'] ?? 0;
            final demo = stats['demo_users'] ?? 0;
            final dau = stats['dau'] ?? 0;
            final mau = stats['mau'] ?? 0;
            final suspended = stats['suspended_accounts'] ?? 0;

            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 650;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildStatCard(
                      label: isKn ? 'ಒಟ್ಟು ಬಳಕೆದಾರರು' : 'Total Registered Users',
                      value: '$total',
                      subtext: '$verified verified • $unverified pending',
                      color: const Color(0xff132C3B),
                      icon: Icons.people_outline,
                      width: isWide ? (constraints.maxWidth - 24) / 3 : constraints.maxWidth,
                    ),
                    _buildStatCard(
                      label: isKn ? 'ಸಕ್ರಿಯ ಅವಧಿಗಳು (15 ನಿಮಿಷ)' : 'Active Sessions (15m)',
                      value: '$activeSess',
                      subtext: isKn ? 'ನೈಜ ಸಮಯದ ಸಂಪರ್ಕಗಳು' : 'Heartbeat active now',
                      color: const Color(0xff0F766E),
                      icon: Icons.sensors,
                      width: isWide ? (constraints.maxWidth - 24) / 3 : constraints.maxWidth,
                    ),
                    _buildStatCard(
                      label: isKn ? 'ಪ್ರಯಾಣಿಕರು vs ಡೆಮೊ' : 'Commuter vs Demo Users',
                      value: '$commuter / $demo',
                      subtext: isKn ? 'ಅಪ್ಲಿಕೇಶನ್ ಬಳಕೆ ಹಂಚಿಕೆ' : 'Distinct user distribution',
                      color: const Color(0xff2563eb),
                      icon: Icons.pie_chart_outline,
                      width: isWide ? (constraints.maxWidth - 24) / 3 : constraints.maxWidth,
                    ),
                    _buildStatCard(
                      label: isKn ? 'ದೈನಂದಿನ / ಮಾಸಿಕ ಸಕ್ರಿಯ (DAU / MAU)' : 'Daily / Monthly Active (DAU/MAU)',
                      value: '$dau / $mau',
                      subtext: isKn ? '24 ಗಂಟೆ / 30 ದಿನಗಳ ಸಕ್ರಿಯ ಬಳಕೆ' : 'Last 24h / 30d unique users',
                      color: const Color(0xff0891b2),
                      icon: Icons.trending_up,
                      width: isWide ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth,
                    ),
                    _buildStatCard(
                      label: isKn ? 'ಅಮಾನತುಗೊಂಡ ಖಾತೆಗಳು' : 'Suspended Accounts',
                      value: '$suspended',
                      subtext: isKn ? 'ನಿರ್ವಾಹಕರಿಂದ ನಿರ್ಬಂಧಿಸಲಾಗಿದೆ' : 'Restricted by admin policy',
                      color: suspended > 0 ? const Color(0xffdc2626) : const Color(0xff64748b),
                      icon: Icons.block,
                      width: isWide ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth,
                    ),
                  ],
                );
              },
            );
          },
        ),
        const SizedBox(height: 24),

        // Search & Filter Bar
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: isKn ? 'ಹೆಸರು ಅಥವಾ ಇಮೇಲ್ ಮೂಲಕ ಹುಡುಕಿ...' : 'Search users by name or email address...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(userFilterProvider.notifier).state = filter.copyWith(search: '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onSubmitted: (val) {
                    ref.read(userFilterProvider.notifier).state = filter.copyWith(search: val.trim());
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: Text(isKn ? 'ಎಲ್ಲಾ' : 'All'),
                      selected: filter.appType == null && filter.status == null,
                      onSelected: (_) {
                        ref.read(userFilterProvider.notifier).state = const UserSearchFilter();
                      },
                    ),
                    FilterChip(
                      label: Text(isKn ? 'ಪ್ರಯಾಣಿಕರು' : 'Commuter'),
                      selected: filter.appType == 'commuter',
                      onSelected: (sel) {
                        ref.read(userFilterProvider.notifier).state = filter.copyWith(appType: sel ? 'commuter' : null);
                      },
                    ),
                    FilterChip(
                      label: Text(isKn ? 'ಡೆಮೊ' : 'Demo'),
                      selected: filter.appType == 'demo',
                      onSelected: (sel) {
                        ref.read(userFilterProvider.notifier).state = filter.copyWith(appType: sel ? 'demo' : null);
                      },
                    ),
                    FilterChip(
                      label: Text(isKn ? 'ಅಮಾನತುಗೊಂಡವರು' : 'Suspended'),
                      selected: filter.status == 'suspended',
                      onSelected: (sel) {
                        ref.read(userFilterProvider.notifier).state = filter.copyWith(status: sel ? 'suspended' : null);
                      },
                    ),
                    FilterChip(
                      label: Text(isKn ? 'ದೃಢೀಕರಿಸದವರು' : 'Unverified'),
                      selected: filter.isVerified == false,
                      onSelected: (sel) {
                        ref.read(userFilterProvider.notifier).state = filter.copyWith(isVerified: sel ? false : null);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Registered User List
        usersAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
          error: (err, _) => Center(child: Text('Error loading users: $err')),
          data: (users) {
            if (users.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const Icon(Icons.person_search_outlined, size: 48, color: Color(0xff94a3b8)),
                      const SizedBox(height: 8),
                      Text(isKn ? 'ಯಾವುದೇ ಬಳಕೆದಾರರು ಕಂಡುಬಂದಿಲ್ಲ' : 'No matching users found.', style: const TextStyle(color: Color(0xff64748b))),
                    ],
                  ),
                ),
              );
            }

            return Column(
              children: users.map((u) => _buildUserCard(u as Map<String, dynamic>, isKn)).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required String subtext,
    required Color color,
    required IconData icon,
    required double width,
  }) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xffe2e8f0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: Color(0xff64748b), fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(value, style: GoogleFonts.spaceGrotesk(fontSize: 20, fontWeight: FontWeight.w800, color: const Color(0xff0f172a))),
                  const SizedBox(height: 2),
                  Text(subtext, style: const TextStyle(fontSize: 11, color: Color(0xff94a3b8))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> u, bool isKn) {
    final id = u['id'] as int? ?? 0;
    final name = u['full_name'] as String? ?? 'User';
    final email = u['email'] as String? ?? '';
    final role = u['role'] as String? ?? 'commuter';
    final status = u['account_status'] as String? ?? 'active';
    final isVerified = u['is_verified'] as bool? ?? false;
    final primaryApp = u['primary_app'] as String? ?? 'commuter';
    final isSuspended = status == 'suspended';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: role == 'admin' ? const Color(0xff0F766E) : const Color(0xff132C3B),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'U',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: role == 'admin' ? const Color(0xff0F766E).withValues(alpha: 0.15) : const Color(0xfff1f5f9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              role.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: role == 'admin' ? const Color(0xff0F766E) : const Color(0xff475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(email, style: const TextStyle(fontSize: 12, color: Color(0xff64748b))),
                    ],
                  ),
                ),
                // Status chips
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isSuspended ? const Color(0xfffef2f2) : const Color(0xfff0fdf4),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: isSuspended ? const Color(0xfff87171) : const Color(0xff86efac)),
                      ),
                      child: Text(
                        isSuspended ? 'SUSPENDED' : 'ACTIVE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: isSuspended ? const Color(0xffb91c1c) : const Color(0xff15803d),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isVerified ? 'VERIFIED' : 'UNVERIFIED',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isVerified ? const Color(0xff0F766E) : const Color(0xfff59e0b),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // Actions row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'App: ${primaryApp.toUpperCase()}',
                  style: const TextStyle(fontSize: 11, color: Color(0xff94a3b8)),
                ),
                Row(
                  children: [
                    // Force Revoke Sessions
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                      icon: const Icon(Icons.power_settings_new, size: 14, color: Color(0xfff59e0b)),
                      label: Text(isKn ? 'ಫೋರ್ಸ್ ಲಾಗ್ ಔಟ್' : 'Revoke Sessions', style: const TextStyle(fontSize: 11, color: Color(0xffd97706))),
                      onPressed: () => _handleRevokeSessions(id, name),
                    ),
                    // Suspend / Reactivate
                    if (role != 'admin')
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                        icon: Icon(isSuspended ? Icons.check_circle_outline : Icons.block, size: 14, color: isSuspended ? const Color(0xff0F766E) : const Color(0xffdc2626)),
                        label: Text(
                          isSuspended ? (isKn ? 'ಪುನಃ ಸಕ್ರಿಯಗೊಳಿಸಿ' : 'Reactivate') : (isKn ? 'ಅಮಾನತುಗೊಳಿಸಿ' : 'Suspend'),
                          style: TextStyle(fontSize: 11, color: isSuspended ? const Color(0xff0F766E) : const Color(0xffdc2626)),
                        ),
                        onPressed: () => isSuspended ? _handleReactivate(id, name) : _handleSuspend(id, name),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleSuspend(int userId, String name) async {
    final token = ref.read(authProvider).accessToken;
    final isKn = ref.read(kannadaModeProvider);
    if (token == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isKn ? 'ಖಾತೆ ಅಮಾನತು ದೃಢೀಕರಿಸಿ' : 'Suspend User Account'),
        content: Text(
          isKn
              ? '$name ಖಾತೆಯನ್ನು ಅಮಾನತುಗೊಳಿಸುವುದರಿಂದ ಅವರ ಎಲ್ಲಾ ಸಕ್ರಿಯ ಸೆಷನ್‌ಗಳನ್ನು ರದ್ದುಗೊಳಿಸಲಾಗುತ್ತದೆ.'
              : 'Suspending $name will immediately revoke all active sessions and block further logins.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(isKn ? 'ರದ್ದುಮಾಡಿ' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xffdc2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isKn ? 'ಅಮಾನತುಗೊಳಿಸಿ' : 'Suspend Account', style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await authApiClient.suspendUser(token, userId, reason: 'Administrative suspension');
        ref.invalidate(adminUserStatsProvider);
        ref.invalidate(adminUsersListProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('User $name suspended successfully.'), backgroundColor: Colors.red),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action failed: $e')));
        }
      }
    }
  }

  Future<void> _handleReactivate(int userId, String name) async {
    final token = ref.read(authProvider).accessToken;
    if (token == null) return;

    try {
      await authApiClient.reactivateUser(token, userId);
      ref.invalidate(adminUserStatsProvider);
      ref.invalidate(adminUsersListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('User $name reactivated successfully.'), backgroundColor: const Color(0xff0F766E)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action failed: $e')));
      }
    }
  }

  Future<void> _handleRevokeSessions(int userId, String name) async {
    final token = ref.read(authProvider).accessToken;
    final isKn = ref.read(kannadaModeProvider);
    if (token == null) return;

    try {
      final res = await authApiClient.revokeUserSessions(token, userId);
      ref.invalidate(adminUserStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isKn ? 'ಸೆಷನ್‌ಗಳನ್ನು ರದ್ದುಗೊಳಿಸಲಾಗಿದೆ' : (res['message']?.toString() ?? 'Sessions revoked.')),
            backgroundColor: const Color(0xff0F766E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action failed: $e')));
      }
    }
  }
}
