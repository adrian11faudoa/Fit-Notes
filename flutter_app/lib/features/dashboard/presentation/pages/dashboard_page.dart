// lib/features/dashboard/presentation/pages/dashboard_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/providers/auth_provider.dart';
import '../../../subscription/domain/providers/subscription_provider.dart';
import '../../../../core/ads/ad_service.dart';
import '../../../workout/providers/dashboard_provider.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  @override
  void initState() {
    super.initState();
    // Preload interstitial for post-workout
    AdService.instance.preloadInterstitial();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final summary = ref.watch(dashboardSummaryProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.accent,
          backgroundColor: AppTheme.surface,
          onRefresh: () => ref.refresh(dashboardSummaryProvider.future),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // ── Header ──────────────────────────────────────
              _Header(user: user),

              // ── Streak Card ──────────────────────────────────
              summary.when(
                data: (data) => _StreakCard(streak: data.currentStreak),
                loading: () => _StreakCardSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Weekly Stats ──────────────────────────────────
              const _SectionHeader(title: 'THIS WEEK', actionLabel: 'View all', actionPath: '/analytics'),
              summary.when(
                data: (data) => _StatsGrid(summary: data),
                loading: () => _StatsGridSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Volume Chart ──────────────────────────────────
              const _SectionHeader(title: 'VOLUME (7 DAYS)'),
              summary.when(
                data: (data) => _VolumeChart(series: data.volumeSeries),
                loading: () => _ChartSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Recent Workouts ───────────────────────────────
              const _SectionHeader(title: 'RECENT', actionLabel: 'History →', actionPath: '/analytics'),
              summary.when(
                data: (data) => _RecentWorkouts(workouts: data.recentWorkouts),
                loading: () => _WorkoutListSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Ad Banner (free users only) ───────────────────
              if (!isPremium) const FitForgeBannerAd(),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      // ── FAB — Start Workout ────────────────────────────────
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/workout'),
        backgroundColor: AppTheme.accent,
        foregroundColor: AppTheme.bg,
        elevation: 4,
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }
}

// ── Header ─────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final UserProfile? user;
  const _Header({this.user});

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_greeting, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                const SizedBox(height: 2),
                Text(
                  (user?.displayName ?? 'Athlete').toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 28,
                    letterSpacing: 1,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => context.push('/profile'),
            child: CircleAvatar(
              radius: 21,
              backgroundColor: AppTheme.accentPurple,
              backgroundImage: user?.avatarUrl != null ? NetworkImage(user!.avatarUrl!) : null,
              child: user?.avatarUrl == null
                  ? Text(
                      (user?.displayName ?? 'A')[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Streak Card ────────────────────────────────────────────────
class _StreakCard extends StatelessWidget {
  final int streak;
  const _StreakCard({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.accent,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          const Text('🔥', style: TextStyle(fontSize: 32)),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$streak',
                style: const TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 36,
                  height: 1,
                  color: AppTheme.bg,
                ),
              ),
              Text(
                streak == 0
                    ? 'START YOUR STREAK TODAY!'
                    : 'DAY STREAK — KEEP IT UP!',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0x99000000),
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Stats Grid ─────────────────────────────────────────────────
class _StatsGrid extends StatelessWidget {
  final DashboardSummary summary;
  const _StatsGrid({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: [
          _StatCard(label: 'Workouts', value: '${summary.weeklyWorkouts}', unit: '/wk',
              delta: '+${summary.weeklyWorkouts} this week'),
          _StatCard(
            label: 'Volume',
            value: summary.weeklyVolumeFormatted,
            unit: 'lbs',
            delta: summary.monthlyVolumeTrend >= 0
                ? '↑ ${summary.monthlyVolumeTrend}% vs last mo'
                : '↓ ${summary.monthlyVolumeTrend.abs()}% vs last mo',
            deltaPositive: summary.monthlyVolumeTrend >= 0,
          ),
          _StatCard(label: 'Best PR', value: summary.topPrValue, unit: 'lbs',
              delta: summary.topPrExercise),
          _StatCard(label: 'Duration', value: summary.avgSessionDurationFormatted,
              delta: 'avg per session'),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final String? delta;
  final bool deltaPositive;

  const _StatCard({
    required this.label,
    required this.value,
    this.unit,
    this.delta,
    this.deltaPositive = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(
            fontSize: 10, color: AppTheme.textSecondary, letterSpacing: 0.8,
          )),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: const TextStyle(
                fontFamily: 'BebasNeue', fontSize: 28, letterSpacing: 0.5, color: AppTheme.textPrimary,
              )),
              if (unit != null) ...[
                const SizedBox(width: 3),
                Text(unit!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ],
            ],
          ),
          if (delta != null)
            Text(
              delta!,
              style: TextStyle(
                fontSize: 10,
                color: deltaPositive ? AppTheme.green : AppTheme.accentRed,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

// ── Volume Chart ───────────────────────────────────────────────
class _VolumeChart extends StatelessWidget {
  final List<VolumeSeries> series;
  const _VolumeChart({required this.series});

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        height: 100,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: const Center(
          child: Text('No workouts yet this week', style: TextStyle(color: AppTheme.textTertiary)),
        ),
      );
    }

    final maxY = series.map((s) => s.volumeKg).reduce((a, b) => a > b ? a : b);

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: 120,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY * 1.2,
          barTouchData: BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, _) {
                  const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                  return Text(
                    days[val.toInt() % 7],
                    style: const TextStyle(fontSize: 9, color: AppTheme.textTertiary),
                  );
                },
              ),
            ),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          barGroups: series.asMap().entries.map((e) {
            final isToday = e.key == series.length - 1;
            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: e.value.volumeKg,
                  color: isToday ? AppTheme.accent : AppTheme.accentPurple.withOpacity(0.6),
                  width: 14,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ],
            );
          }).toList(),
        ),
        duration: const Duration(milliseconds: 400),
      ),
    );
  }
}

// ── Recent Workouts ────────────────────────────────────────────
class _RecentWorkouts extends StatelessWidget {
  final List<RecentWorkout> workouts;
  const _RecentWorkouts({required this.workouts});

  static const _categoryColors = {
    'Chest': AppTheme.accentPurple,
    'Back': AppTheme.green,
    'Legs': AppTheme.accentRed,
    'Shoulders': AppTheme.orange,
    'Arms': AppTheme.accentPurple,
    'Core': AppTheme.orange,
    'Cardio': AppTheme.green,
  };

  static const _categoryIcons = {
    'Chest': Icons.fitness_center,
    'Back': Icons.expand,
    'Legs': Icons.directions_run,
    'Shoulders': Icons.arrow_upward,
    'Arms': Icons.sports_martial_arts,
    'Core': Icons.radio_button_checked,
    'Cardio': Icons.monitor_heart,
  };

  @override
  Widget build(BuildContext context) {
    if (workouts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppTheme.border, width: 0.5),
          ),
          child: Column(
            children: [
              const Icon(Icons.fitness_center, size: 40, color: AppTheme.textTertiary),
              const SizedBox(height: 12),
              const Text('No workouts yet', style: TextStyle(color: AppTheme.textSecondary)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => context.push('/workout'),
                child: const Text('START FIRST WORKOUT'),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: workouts.map((w) {
          final color = _categoryColors[w.primaryMuscle] ?? AppTheme.accentPurple;
          final icon = _categoryIcons[w.primaryMuscle] ?? Icons.fitness_center;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      const SizedBox(height: 3),
                      Text(
                        '${w.relativeDate} · ${w.durationFormatted} · ${w.volumeFormatted} lbs',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18, color: AppTheme.textTertiary),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Shared widgets ─────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final String? actionPath;

  const _SectionHeader({required this.title, this.actionLabel, this.actionPath});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(
            fontSize: 11, fontWeight: FontWeight.w600,
            letterSpacing: 1.2, color: AppTheme.textSecondary,
          )),
          if (actionLabel != null)
            GestureDetector(
              onTap: () => context.push(actionPath ?? '/'),
              child: Text(actionLabel!, style: const TextStyle(
                fontSize: 12, color: AppTheme.accentPurple,
              )),
            ),
        ],
      ),
    );
  }
}

// ── Skeleton loaders ───────────────────────────────────────────
class _StreakCardSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: 80,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}

class _StatsGridSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: List.generate(
          4,
          (_) => Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: 120,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}

class _WorkoutListSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: List.generate(
          3,
          (_) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            height: 70,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
        ),
      ),
    );
  }
}
