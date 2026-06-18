// lib/features/analytics/presentation/pages/analytics_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ads/ad_service.dart';
import '../../../subscription/domain/providers/subscription_provider.dart';
import '../providers/analytics_provider.dart';

class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key});

  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage> {
  int _selectedPeriodDays = 30;
  static const _periods = [
    (label: '7D', days: 7),
    (label: '1M', days: 30),
    (label: '3M', days: 90),
    (label: '1Y', days: 365),
  ];

  @override
  Widget build(BuildContext context) {
    final isPremium = ref.watch(isPremiumProvider);
    final summary = ref.watch(analyticsSummaryProvider);
    final volume = ref.watch(analyticsVolumeProvider(_selectedPeriodDays));
    final muscles = ref.watch(analyticsMusclesProvider(_selectedPeriodDays));
    final prs = ref.watch(analyticsRecordsProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.accent,
          backgroundColor: AppTheme.surface,
          onRefresh: () async {
            ref.invalidate(analyticsSummaryProvider);
            ref.invalidate(analyticsVolumeProvider(_selectedPeriodDays));
            ref.invalidate(analyticsMusclesProvider(_selectedPeriodDays));
          },
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // ── Header ─────────────────────────────────────
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text('ANALYTICS',
                    style: TextStyle(
                        fontFamily: 'BebasNeue', fontSize: 28, letterSpacing: 1)),
              ),

              // ── Period Selector ─────────────────────────────
              _PeriodSelector(
                periods: _periods,
                selected: _selectedPeriodDays,
                onChanged: (d) => setState(() => _selectedPeriodDays = d),
              ),

              // ── Summary Stats ───────────────────────────────
              summary.when(
                data: (s) => _SummaryCards(summary: s),
                loading: () => _SummaryCardsSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Volume Chart ────────────────────────────────
              const _ChartHeader(title: 'TOTAL VOLUME', subtitle: 'lbs lifted over time'),
              volume.when(
                data: (v) => _VolumeLineChart(series: v),
                loading: () => _ChartSkeleton(height: 200),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Muscle Distribution ─────────────────────────
              const _ChartHeader(title: 'MUSCLE DISTRIBUTION', subtitle: 'volume by muscle group'),
              muscles.when(
                data: (m) => _MuscleDistributionChart(muscles: m),
                loading: () => _ChartSkeleton(height: 220),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── Personal Records ────────────────────────────
              const _SectionHeader(title: 'PERSONAL RECORDS'),
              prs.when(
                data: (records) => _PRList(records: records),
                loading: () => _PRListSkeleton(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // ── AI Insights (Premium) ───────────────────────
              if (isPremium)
                _AIInsightsCard()
              else
                _UpgradeInsightsCard(),

              // ── Ad banner (free users) ──────────────────────
              if (!isPremium) const FitForgeBannerAd(),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Period Selector ────────────────────────────────────────────
class _PeriodSelector extends StatelessWidget {
  final List<({String label, int days})> periods;
  final int selected;
  final ValueChanged<int> onChanged;

  const _PeriodSelector({
    required this.periods,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: periods.map((p) {
          final isActive = p.days == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(p.days),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isActive ? AppTheme.accentPurple : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  p.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isActive ? Colors.white : AppTheme.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Summary Cards ──────────────────────────────────────────────
class _SummaryCards extends StatelessWidget {
  final AnalyticsSummaryData summary;
  const _SummaryCards({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: [
          _StatCard(
            label: 'TOTAL WORKOUTS',
            value: '${summary.totalWorkouts}',
            sub: 'all time',
            color: AppTheme.accentPurple,
          ),
          _StatCard(
            label: 'TOTAL VOLUME',
            value: summary.totalVolumeFormatted,
            sub: 'lbs lifted',
            color: AppTheme.accent,
          ),
          _StatCard(
            label: 'AVG SESSION',
            value: '${summary.avgSessionDurationMins}',
            sub: 'minutes',
            color: AppTheme.green,
          ),
          _StatCard(
            label: 'MONTHLY TREND',
            value: '${summary.monthlyVolumeTrend > 0 ? '+' : ''}${summary.monthlyVolumeTrend}%',
            sub: 'vs last month',
            color: summary.monthlyVolumeTrend >= 0 ? AppTheme.green : AppTheme.accentRed,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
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
          Text(label,
              style: const TextStyle(
                  fontSize: 9,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w600)),
          Text(value,
              style: TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 28,
                  letterSpacing: 0.5,
                  color: color)),
          Text(sub,
              style: const TextStyle(fontSize: 10, color: AppTheme.textTertiary)),
        ],
      ),
    );
  }
}

// ── Volume Line Chart ──────────────────────────────────────────
class _VolumeLineChart extends StatelessWidget {
  final List<VolumePoint> series;
  const _VolumeLineChart({required this.series});

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return _EmptyChart(message: 'No workout data for this period');
    }

    final maxY = series.map((s) => s.volumeKg).reduce((a, b) => a > b ? a : b);
    final spots = series.asMap().entries
        .map((e) => FlSpot(e.key.toDouble(), e.value.volumeKg))
        .toList();

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      height: 200,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxY * 1.2,
          clipData: const FlClipData.all(),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppTheme.accentPurple,
              barWidth: 2.5,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, _, __, ___) => FlDotCirclePainter(
                  radius: spot.x == spots.last.x ? 5 : 3,
                  color: spot.x == spots.last.x
                      ? AppTheme.accent
                      : AppTheme.accentPurple,
                  strokeWidth: 0,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppTheme.accentPurple.withOpacity(0.3),
                    AppTheme.accentPurple.withOpacity(0),
                  ],
                ),
              ),
            ),
          ],
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: (series.length / 4).ceilToDouble(),
                getTitlesWidget: (val, _) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= series.length) {
                    return const SizedBox.shrink();
                  }
                  final d = series[idx].date;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${d.day}/${d.month}',
                      style: const TextStyle(
                          fontSize: 9, color: AppTheme.textTertiary),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, _) {
                  final lbs = val * 2.205;
                  return Text(
                    lbs >= 1000 ? '${(lbs / 1000).toStringAsFixed(0)}k' : lbs.toStringAsFixed(0),
                    style: const TextStyle(
                        fontSize: 9, color: AppTheme.textTertiary),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: AppTheme.border,
              strokeWidth: 0.5,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppTheme.surface2,
              getTooltipItems: (spots) => spots.map((spot) {
                final lbs = spot.y * 2.205;
                return LineTooltipItem(
                  '${lbs >= 1000 ? '${(lbs / 1000).toStringAsFixed(1)}k' : lbs.toStringAsFixed(0)} lbs',
                  const TextStyle(
                      color: AppTheme.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                );
              }).toList(),
            ),
          ),
        ),
        duration: const Duration(milliseconds: 500),
      ),
    );
  }
}

// ── Muscle Distribution ────────────────────────────────────────
class _MuscleDistributionChart extends StatelessWidget {
  final List<MuscleData> muscles;
  const _MuscleDistributionChart({required this.muscles});

  static const _colors = [
    AppTheme.accentPurple,
    AppTheme.accentRed,
    AppTheme.green,
    AppTheme.orange,
    AppTheme.accent,
    Color(0xFF00D2FF),
    Color(0xFFFF6B9D),
  ];

  @override
  Widget build(BuildContext context) {
    if (muscles.isEmpty) {
      return _EmptyChart(message: 'Log workouts to see muscle distribution');
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        children: muscles.take(6).toList().asMap().entries.map((e) {
          final muscle = e.value;
          final color = _colors[e.key % _colors.length];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: Text(
                        muscle.muscle,
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: muscle.percentage / 100,
                          backgroundColor: AppTheme.surface2,
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                          minHeight: 6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 32,
                      child: Text(
                        '${muscle.percentage}%',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11,
                            color: color,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── PR List ────────────────────────────────────────────────────
class _PRList extends StatelessWidget {
  final List<PRRecord> records;
  const _PRList({required this.records});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Center(
          child: Text('No personal records yet. Keep lifting!',
              style: TextStyle(color: AppTheme.textTertiary, fontSize: 13)),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: records.take(10).map((pr) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppTheme.border, width: 0.5),
          ),
          child: Row(
            children: [
              const Text('🏆', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pr.exerciseName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w500, fontSize: 14)),
                    Text(
                      _recordTypeLabel(pr.recordType),
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    pr.valueFormatted,
                    style: const TextStyle(
                      fontFamily: 'BebasNeue',
                      fontSize: 22,
                      color: AppTheme.accent,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    pr.dateFormatted,
                    style: const TextStyle(
                        fontSize: 10, color: AppTheme.textTertiary),
                  ),
                ],
              ),
            ],
          ),
        )).toList(),
      ),
    );
  }

  String _recordTypeLabel(String type) {
    return switch (type) {
      'max_weight' => 'Max Weight',
      'max_reps' => 'Max Reps',
      'max_1rm' => 'Est. 1 Rep Max',
      'max_volume' => 'Max Volume',
      _ => type,
    };
  }
}

// ── AI Insights Card ───────────────────────────────────────────
class _AIInsightsCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(analyticsInsightsProvider);

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('🤖', style: TextStyle(fontSize: 18)),
              SizedBox(width: 8),
              Text('AI INSIGHTS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                    color: AppTheme.accentPurple,
                  )),
            ],
          ),
          const SizedBox(height: 12),
          insights.when(
            data: (list) => Column(
              children: list.map((insight) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('→ ',
                        style: TextStyle(
                            color: AppTheme.accent,
                            fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(insight,
                          style: const TextStyle(
                              fontSize: 13, color: AppTheme.textPrimary,
                              height: 1.4)),
                    ),
                  ],
                ),
              )).toList(),
            ),
            loading: () => const Center(
                child: CircularProgressIndicator(
                    color: AppTheme.accentPurple, strokeWidth: 2)),
            error: (_, __) => const Text('Could not load insights.',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _UpgradeInsightsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/profile/subscription'),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.accentPurple.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                  child: Text('🤖', style: TextStyle(fontSize: 22))),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Unlock AI Insights',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(
                      'Plateau detection, fatigue analysis & smart recommendations',
                      style: TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.accentPurple,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('PRO',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.5)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared helpers ─────────────────────────────────────────────
class _ChartHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const _ChartHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: AppTheme.textSecondary)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(
                  fontSize: 10, color: AppTheme.textTertiary)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
    child: Text(title,
        style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: AppTheme.textSecondary)),
  );
}

class _EmptyChart extends StatelessWidget {
  final String message;
  const _EmptyChart({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: 100,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Center(
          child: Text(message,
              style: const TextStyle(
                  color: AppTheme.textTertiary, fontSize: 13))),
    );
  }
}

class _ChartSkeleton extends StatelessWidget {
  final double height;
  const _ChartSkeleton({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}

class _SummaryCardsSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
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
              )),
    ),
  );
}

class _PRListSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      children: List.generate(
          3,
          (_) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              )),
    ),
  );
}
