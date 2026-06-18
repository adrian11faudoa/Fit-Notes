// lib/features/workout/presentation/pages/workout_summary_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ads/ad_service.dart';
import '../../../subscription/domain/providers/subscription_provider.dart';
import '../providers/active_workout_provider.dart';

class WorkoutSummaryPage extends ConsumerStatefulWidget {
  const WorkoutSummaryPage({super.key});

  @override
  ConsumerState<WorkoutSummaryPage> createState() =>
      _WorkoutSummaryPageState();
}

class _WorkoutSummaryPageState extends ConsumerState<WorkoutSummaryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _confettiCtrl;

  @override
  void initState() {
    super.initState();
    _confettiCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500))
      ..forward();
    HapticFeedback.heavyImpact();

    // Show post-workout interstitial for free users
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final isPremium = ref.read(isPremiumProvider);
      if (!isPremium) {
        await Future.delayed(const Duration(seconds: 1));
        await AdService.instance.showPostWorkoutInterstitial();
      }
    });
  }

  @override
  void dispose() {
    _confettiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workout = ref.watch(activeWorkoutProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 20),

            // ── Trophy + Title ──────────────────────────────
            ScaleTransition(
              scale: CurvedAnimation(
                  parent: _confettiCtrl, curve: Curves.elasticOut),
              child: Column(
                children: [
                  const Text('🏆', style: TextStyle(fontSize: 72)),
                  const SizedBox(height: 12),
                  const Text(
                    'WORKOUT COMPLETE!',
                    style: TextStyle(
                      fontFamily: 'BebasNeue',
                      fontSize: 32,
                      letterSpacing: 2,
                      color: AppTheme.accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    workout.name,
                    style: const TextStyle(
                        fontSize: 15, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // ── Stats Row ────────────────────────────────────
            _StatsRow(workout: workout),

            const SizedBox(height: 24),

            // ── PR Badges ────────────────────────────────────
            if (workout.exercises.any((we) =>
                we.sets.any((s) => s.isPr))) ...[
              const _SectionHeader('NEW PERSONAL RECORDS 🎉'),
              const SizedBox(height: 8),
              ...workout.exercises.expand((we) => we.sets
                  .where((s) => s.isPr)
                  .map((s) => _PRBadge(
                        exerciseName: we.exercise.name,
                        set: s,
                      ))),
              const SizedBox(height: 16),
            ],

            // ── Exercise Summary ─────────────────────────────
            const _SectionHeader('EXERCISES'),
            const SizedBox(height: 8),
            ...workout.exercises.map((we) => _ExerciseSummaryCard(we: we)),

            const SizedBox(height: 24),

            // ── Actions ──────────────────────────────────────
            ElevatedButton(
              onPressed: () => context.go('/home'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54)),
              child: const Text('BACK TO HOME'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _shareWorkout(context, workout),
              icon: const Icon(Icons.share, size: 18),
              label: const Text('Share Workout'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }

  void _shareWorkout(BuildContext context, ActiveWorkout workout) {
    final text = '''
💪 Just crushed ${workout.name}!
⏱ ${_durationStr(DateTime.now().difference(workout.startedAt))}
🏋️ ${workout.totalVolumeFormatted} lbs total volume
${workout.exercises.length} exercises · ${workout.completedSets} sets

Tracked with FitForge 🔥
''';
    // Share via share_plus
    // Share.share(text);
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Workout summary copied to clipboard!'),
          backgroundColor: AppTheme.green),
    );
  }

  String _durationStr(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }
}

// ── Stats Row ──────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final ActiveWorkout workout;
  const _StatsRow({required this.workout});

  @override
  Widget build(BuildContext context) {
    final duration = DateTime.now().difference(workout.startedAt);
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60);
    final durationStr = h > 0 ? '${h}h ${m}m' : '${m}m';

    return Row(
      children: [
        _Stat(icon: '⏱', label: 'Duration', value: durationStr),
        _Divider(),
        _Stat(icon: '🏋️', label: 'Volume', value: '${workout.totalVolumeFormatted} lbs'),
        _Divider(),
        _Stat(icon: '✅', label: 'Sets', value: '${workout.completedSets}'),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  const _Stat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppTheme.border, width: 0.5),
        ),
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 6),
            Text(value,
                style: const TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 22,
                    letterSpacing: 0.5,
                    color: AppTheme.accent)),
            Text(label,
                style: const TextStyle(
                    fontSize: 10, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 8);
}

// ── PR Badge ───────────────────────────────────────────────────
class _PRBadge extends StatelessWidget {
  final String exerciseName;
  final SetState set;
  const _PRBadge({required this.exerciseName, required this.set});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.accent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: AppTheme.accent.withOpacity(0.3), width: 0.5),
      ),
      child: Row(
        children: [
          const Text('🏆', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exerciseName,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 14)),
                Text(
                  '${((set.weightKg ?? 0) * 2.205).toStringAsFixed(0)} lbs × ${set.reps ?? 0} reps',
                  style: const TextStyle(
                      fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            'NEW PR!',
            style: const TextStyle(
              fontFamily: 'BebasNeue',
              fontSize: 16,
              color: AppTheme.accent,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Exercise Summary Card ──────────────────────────────────────
class _ExerciseSummaryCard extends StatelessWidget {
  final WorkoutExerciseState we;
  const _ExerciseSummaryCard({required this.we});

  @override
  Widget build(BuildContext context) {
    final completedSets = we.sets.where((s) => s.isCompleted).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(we.exercise.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 14)),
              ),
              Text(
                '${completedSets.length} sets',
                style: const TextStyle(
                    fontSize: 12, color: AppTheme.textSecondary),
              ),
            ],
          ),
          if (completedSets.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: completedSets.map((s) {
                final weight =
                    ((s.weightKg ?? 0) * 2.205).toStringAsFixed(0);
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: s.isPr
                        ? AppTheme.accent.withOpacity(0.1)
                        : AppTheme.surface2,
                    borderRadius: BorderRadius.circular(6),
                    border: s.isPr
                        ? Border.all(
                            color: AppTheme.accent.withOpacity(0.4),
                            width: 0.5)
                        : null,
                  ),
                  child: Text(
                    '${s.reps ?? 0} × $weight lbs${s.isPr ? ' 🏆' : ''}',
                    style: TextStyle(
                      fontSize: 11,
                      color: s.isPr
                          ? AppTheme.accent
                          : AppTheme.textSecondary,
                      fontWeight: s.isPr
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
          color: AppTheme.textSecondary,
        ),
      );
}
