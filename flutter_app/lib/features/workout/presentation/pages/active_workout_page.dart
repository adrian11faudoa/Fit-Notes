import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/fitforge_button.dart';
import '../providers/active_workout_provider.dart';
import '../providers/rest_timer_provider.dart';
import '../widgets/exercise_set_row.dart';
import '../widgets/rest_timer_widget.dart';
import '../widgets/pr_banner.dart';
import '../../exercises/presentation/pages/exercise_picker_page.dart';

class ActiveWorkoutPage extends ConsumerStatefulWidget {
  const ActiveWorkoutPage({super.key});

  @override
  ConsumerState<ActiveWorkoutPage> createState() => _ActiveWorkoutPageState();
}

class _ActiveWorkoutPageState extends ConsumerState<ActiveWorkoutPage>
    with WidgetsBindingObserver {
  late final Timer _elapsedTimer;
  Duration _elapsed = Duration.zero;
  DateTime? _startTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTime = ref.read(activeWorkoutProvider).startedAt;
    _startElapsedTimer();
  }

  void _startElapsedTimer() {
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_startTime != null) {
        setState(() => _elapsed = DateTime.now().difference(_startTime!));
      }
    });
  }

  @override
  void dispose() {
    _elapsedTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String get _elapsedFormatted {
    final h = _elapsed.inHours;
    final m = _elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = _elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final workout = ref.watch(activeWorkoutProvider);
    final restTimer = ref.watch(restTimerProvider);
    final newPR = ref.watch(newPrProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(workout),
            if (restTimer.isActive) const RestTimerWidget(),
            if (newPR != null) PrBanner(pr: newPR),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 100),
                itemCount: workout.exercises.length + 1,
                itemBuilder: (context, index) {
                  if (index == workout.exercises.length) {
                    return _buildActions(context);
                  }
                  return _ExerciseBlock(
                    exerciseIndex: index,
                    workoutExercise: workout.exercises[index],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ActiveWorkout workout) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  workout.name.toUpperCase(),
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontSize: 26,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.accentRed.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LiveDot(),
                    const SizedBox(width: 5),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.accentRed,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                _elapsedFormatted,
                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const Text(' · ', style: TextStyle(color: AppTheme.textTertiary)),
              Text(
                '${workout.exercises.length} exercises',
                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const Text(' · ', style: TextStyle(color: AppTheme.textTertiary)),
              Text(
                '${workout.totalVolumeFormatted} lbs',
                style: const TextStyle(fontSize: 13, color: AppTheme.green),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        children: [
          OutlinedButton.icon(
            onPressed: () => _addExercise(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Exercise'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => _finishWorkout(context),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
            child: const Text('FINISH WORKOUT'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _discardWorkout(context),
            child: const Text(
              'Discard Workout',
              style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addExercise(BuildContext context) async {
    final exercise = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExercisePickerPage()),
    );
    if (exercise != null) {
      ref.read(activeWorkoutProvider.notifier).addExercise(exercise);
    }
  }

  Future<void> _finishWorkout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Finish Workout?'),
        content: Text(
          'Great session! ${_elapsedFormatted} of hard work.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Going'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('FINISH'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(activeWorkoutProvider.notifier).finishWorkout();
      if (mounted) Navigator.pushReplacementNamed(context, '/workout-summary');
    }
  }

  Future<void> _discardWorkout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Discard Workout?'),
        content: const Text(
          'This will delete your current session. This cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard', style: TextStyle(color: AppTheme.accentRed)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      ref.read(activeWorkoutProvider.notifier).discardWorkout();
      Navigator.pop(context);
    }
  }
}

// ── Exercise Block ─────────────────────────────────────────────

class _ExerciseBlock extends ConsumerWidget {
  final int exerciseIndex;
  final WorkoutExerciseState workoutExercise;

  const _ExerciseBlock({
    required this.exerciseIndex,
    required this.workoutExercise,
  });

  static const List<Color> _indexColors = [
    AppTheme.accentPurple,
    AppTheme.accentRed,
    AppTheme.green,
    AppTheme.orange,
    AppTheme.accent,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = _indexColors[exerciseIndex % _indexColors.length];

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        children: [
          // Exercise header
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Center(
                    child: Text(
                      '${exerciseIndex + 1}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(workoutExercise.exercise.name,
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                      Text(
                        workoutExercise.exercise.primaryMuscle,
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textTertiary),
                  onPressed: () => _showExerciseOptions(context, ref),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Sets header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: const [
                SizedBox(width: 28, child: Text('Set', style: TextStyle(fontSize: 10, color: AppTheme.textTertiary, letterSpacing: 0.5))),
                SizedBox(width: 8),
                Expanded(child: Text('Prev', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: AppTheme.textTertiary, letterSpacing: 0.5))),
                SizedBox(width: 8),
                Expanded(child: Text('lbs', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: AppTheme.textTertiary, letterSpacing: 0.5))),
                SizedBox(width: 8),
                Expanded(child: Text('Reps', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: AppTheme.textTertiary, letterSpacing: 0.5))),
                SizedBox(width: 8),
                SizedBox(width: 36),
              ],
            ),
          ),
          // Sets
          ...workoutExercise.sets.asMap().entries.map((entry) {
            return ExerciseSetRow(
              exerciseIndex: exerciseIndex,
              setIndex: entry.key,
              set: entry.value,
            );
          }),
          // Add set
          InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              ref.read(activeWorkoutProvider.notifier)
                  .addSet(exerciseIndex);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.border, width: 0.5)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 16, color: AppTheme.accentPurple),
                  SizedBox(width: 6),
                  Text('Add Set', style: TextStyle(fontSize: 13, color: AppTheme.accentPurple, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showExerciseOptions(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface2,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.swap_horiz, color: AppTheme.textSecondary),
              title: const Text('Replace Exercise'),
              onTap: () { Navigator.pop(ctx); },
            ),
            ListTile(
              leading: const Icon(Icons.link, color: AppTheme.textSecondary),
              title: const Text('Add to Superset'),
              onTap: () { Navigator.pop(ctx); },
            ),
            ListTile(
              leading: const Icon(Icons.history, color: AppTheme.textSecondary),
              title: const Text('View Exercise History'),
              onTap: () { Navigator.pop(ctx); },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppTheme.accentRed),
              title: const Text('Remove Exercise', style: TextStyle(color: AppTheme.accentRed)),
              onTap: () {
                Navigator.pop(ctx);
                ref.read(activeWorkoutProvider.notifier).removeExercise(exerciseIndex);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Live Dot Indicator ─────────────────────────────────────────

class _LiveDot extends StatefulWidget {
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: AppTheme.accentRed.withOpacity(_anim.value),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
