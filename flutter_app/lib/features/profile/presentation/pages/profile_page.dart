// lib/features/profile/presentation/pages/profile_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/providers/auth_provider.dart';
import '../../../subscription/domain/providers/subscription_provider.dart';
import '../../../analytics/presentation/providers/analytics_provider.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final tier = ref.watch(subscriptionProvider).tier;
    final summary = ref.watch(analyticsSummaryProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // ── Avatar + Name ─────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Column(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: AppTheme.accentPurple,
                        backgroundImage: user?.avatarUrl != null
                            ? NetworkImage(user!.avatarUrl!)
                            : null,
                        child: user?.avatarUrl == null
                            ? Text(
                                (user?.displayName ?? 'A')[0].toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 32,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600),
                              )
                            : null,
                      ),
                      if (isPremium)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppTheme.accent,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text('⚡',
                                  style: TextStyle(fontSize: 14)),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    (user?.displayName ?? 'Athlete').toUpperCase(),
                    style: const TextStyle(
                        fontFamily: 'BebasNeue',
                        fontSize: 26,
                        letterSpacing: 1),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user?.email ?? '',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  if (isPremium) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.accentPurple.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: AppTheme.accentPurple.withOpacity(0.4)),
                      ),
                      child: Text(
                        '⚡ ${tier.displayName}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.accentPurple,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // ── Lifetime Stats ────────────────────────────────
            summary.when(
              data: (s) => _StatsBar(summary: s),
              loading: () => const SizedBox(height: 60),
              error: (_, __) => const SizedBox.shrink(),
            ),

            const SizedBox(height: 16),

            // ── Premium Upgrade Banner (free users) ───────────
            if (!isPremium)
              _UpgradeBanner(),

            // ── Menu Sections ─────────────────────────────────
            _MenuSection(
              title: 'TRAINING',
              items: [
                _MenuItem(
                  icon: Icons.emoji_events_outlined,
                  iconColor: AppTheme.accent,
                  label: 'Personal Records',
                  subtitle: 'Your all-time bests',
                  onTap: () => context.push('/profile/records'),
                ),
                _MenuItem(
                  icon: Icons.monitor_weight_outlined,
                  iconColor: AppTheme.orange,
                  label: 'Body Measurements',
                  subtitle: 'Track weight & body fat',
                  onTap: () => context.push('/profile/measurements'),
                ),
              ],
            ),

            _MenuSection(
              title: 'ACCOUNT',
              items: [
                _MenuItem(
                  icon: Icons.cloud_outlined,
                  iconColor: AppTheme.green,
                  label: 'Cloud Backup',
                  subtitle: isPremium ? 'Auto-sync enabled ✓' : 'Upgrade for unlimited sync',
                  onTap: () {},
                ),
                _MenuItem(
                  icon: Icons.download_outlined,
                  iconColor: AppTheme.accentPurple,
                  label: 'Export Data',
                  subtitle: 'CSV · JSON formats',
                  locked: !isPremium,
                  onTap: isPremium
                      ? () => _exportData(context, ref)
                      : () => context.push('/profile/subscription'),
                ),
              ],
            ),

            _MenuSection(
              title: 'APP',
              items: [
                _MenuItem(
                  icon: Icons.settings_outlined,
                  iconColor: AppTheme.textSecondary,
                  label: 'Settings',
                  subtitle: 'Units · Notifications · Theme',
                  onTap: () => context.push('/profile/settings'),
                ),
                _MenuItem(
                  icon: Icons.star_outline,
                  iconColor: AppTheme.accent,
                  label: 'Rate FitForge',
                  subtitle: 'Enjoying the app? Leave a review!',
                  onTap: () {},
                ),
                _MenuItem(
                  icon: Icons.logout,
                  iconColor: AppTheme.accentRed,
                  label: 'Log Out',
                  onTap: () => _confirmLogout(context, ref),
                ),
              ],
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('FitForge v1.0.0',
                    style: TextStyle(
                        fontSize: 11, color: AppTheme.textTertiary)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Preparing export... Check your downloads.'),
          backgroundColor: AppTheme.green),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Log out?'),
        content: const Text('Your local data stays on device.',
            style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out',
                style: TextStyle(color: AppTheme.accentRed)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(authNotifierProvider.notifier).logout();
    }
  }
}

// ── Stats Bar ──────────────────────────────────────────────────
class _StatsBar extends StatelessWidget {
  final AnalyticsSummaryData summary;
  const _StatsBar({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Row(
        children: [
          _Stat(value: '${summary.totalWorkouts}', label: 'Workouts'),
          _VertDivider(),
          _Stat(value: '${summary.currentStreak}', label: 'Streak'),
          _VertDivider(),
          _Stat(
              value: summary.totalVolumeFormatted,
              label: 'lbs lifted'),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 0.5)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 10, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _VertDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
      width: 0.5, height: 40, color: AppTheme.border);
}

// ── Upgrade Banner ─────────────────────────────────────────────
class _UpgradeBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/profile/subscription'),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.accentPurple.withOpacity(0.15),
              AppTheme.accent.withOpacity(0.05),
            ],
          ),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
              color: AppTheme.accentPurple.withOpacity(0.4), width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.accentPurple,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                  child: Text('⚡', style: TextStyle(fontSize: 22))),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Upgrade to Pro',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15)),
                  Text('Remove ads · AI coach · Advanced analytics',
                      style: TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: AppTheme.accentPurple, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── Menu Section ───────────────────────────────────────────────
class _MenuSection extends StatelessWidget {
  final String title;
  final List<_MenuItem> items;
  const _MenuSection({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 10,
                    color: AppTheme.textTertiary,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600)),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Column(
              children: items.asMap().entries.map((e) {
                final isLast = e.key == items.length - 1;
                return Column(
                  children: [
                    e.value,
                    if (!isLast)
                      const Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: AppTheme.border),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String? subtitle;
  final bool locked;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.subtitle,
    this.locked = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(
                            fontSize: 11, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            if (locked)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.accentPurple.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text('PRO',
                    style: TextStyle(
                        fontSize: 9,
                        color: AppTheme.accentPurple,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5)),
              )
            else
              const Icon(Icons.chevron_right,
                  size: 16, color: AppTheme.textTertiary),
          ],
        ),
      ),
    );
  }
}
