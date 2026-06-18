// lib/features/workout/widgets/rest_timer_widget.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/active_workout_provider.dart';

class RestTimerWidget extends ConsumerWidget {
  const RestTimerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(restTimerProvider);
    final notifier = ref.read(restTimerProvider.notifier);

    if (!timer.isActive) return const SizedBox.shrink();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.green.withOpacity(0.4), width: 0.5),
      ),
      child: Row(
        children: [
          // Progress ring
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: timer.progress,
                  strokeWidth: 3,
                  backgroundColor: AppTheme.green.withOpacity(0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.green),
                ),
                Text(
                  '💤',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Timer info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REST TIMER',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                    color: AppTheme.green,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timer.formatted,
                  style: const TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 28,
                    letterSpacing: 2,
                    color: AppTheme.green,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
          // Controls
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.refresh, color: AppTheme.textSecondary, size: 20),
                onPressed: notifier.reset,
                tooltip: 'Reset',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: notifier.skip,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.green.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.green.withOpacity(0.3), width: 0.5),
                  ),
                  child: const Text(
                    'Skip',
                    style: TextStyle(fontSize: 12, color: AppTheme.green, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ================================================================
// lib/features/workout/widgets/pr_banner.dart
// ================================================================
import 'package:flutter/material.dart';
import '../providers/active_workout_provider.dart';
import '../../../core/theme/app_theme.dart';

class PrBanner extends StatefulWidget {
  final NewPR pr;
  const PrBanner({super.key, required this.pr});

  @override
  State<PrBanner> createState() => _PrBannerState();
}

class _PrBannerState extends State<PrBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _slide = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();

    // Auto-dismiss after 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) _ctrl.reverse();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.accent.withOpacity(0.1),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppTheme.accent.withOpacity(0.4), width: 1),
          ),
          child: Row(
            children: [
              const Text('🏆', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NEW PERSONAL RECORD!',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: AppTheme.accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.pr.exerciseName,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    Text(
                      '${_recordLabel(widget.pr.recordType)}: ${_formatValue(widget.pr.value, widget.pr.recordType)}',
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _recordLabel(String type) => switch (type) {
    'max_weight' => 'Max Weight',
    'max_1rm' => 'Est. 1RM',
    'max_reps' => 'Max Reps',
    _ => type,
  };

  String _formatValue(double val, String type) {
    if (type == 'max_reps') return '${val.toInt()} reps';
    final lbs = val * 2.205;
    return '${lbs.toStringAsFixed(0)} lbs';
  }
}

// ================================================================
// lib/features/workout/widgets/exercise_set_row.dart
// ================================================================
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/active_workout_provider.dart';
import '../../../core/theme/app_theme.dart';

class ExerciseSetRow extends ConsumerWidget {
  final int exerciseIndex;
  final int setIndex;
  final SetState set;

  const ExerciseSetRow({
    super.key,
    required this.exerciseIndex,
    required this.setIndex,
    required this.set,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWarmup = set.setType == 'warmup';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: set.isCompleted
            ? AppTheme.green.withOpacity(0.05)
            : Colors.transparent,
      ),
      child: Row(
        children: [
          // Set number
          SizedBox(
            width: 28,
            child: Text(
              isWarmup ? 'W${setIndex}' : '${setIndex + 1}',
              style: TextStyle(
                fontSize: 12,
                color: isWarmup ? AppTheme.orange : AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Previous
          Expanded(
            child: Text(
              '—',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppTheme.textTertiary),
            ),
          ),
          const SizedBox(width: 8),
          // Weight input
          Expanded(
            child: _NumberInput(
              value: set.weightKg,
              placeholder: '0',
              onChanged: (v) => ref
                  .read(activeWorkoutProvider.notifier)
                  .updateSet(exerciseIndex, setIndex, weightKg: v),
            ),
          ),
          const SizedBox(width: 8),
          // Reps input
          Expanded(
            child: _NumberInput(
              value: set.reps?.toDouble(),
              placeholder: '0',
              isInteger: true,
              onChanged: (v) => ref
                  .read(activeWorkoutProvider.notifier)
                  .updateSet(exerciseIndex, setIndex, reps: v?.toInt()),
            ),
          ),
          const SizedBox(width: 8),
          // Checkmark
          GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              ref.read(activeWorkoutProvider.notifier).updateSet(
                    exerciseIndex,
                    setIndex,
                    isCompleted: !set.isCompleted,
                  );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: set.isCompleted ? AppTheme.green : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: set.isCompleted ? AppTheme.green : AppTheme.border2,
                  width: set.isCompleted ? 0 : 1.5,
                ),
              ),
              child: Icon(
                Icons.check,
                size: 18,
                color: set.isCompleted ? Colors.white : Colors.transparent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberInput extends StatefulWidget {
  final double? value;
  final String placeholder;
  final bool isInteger;
  final ValueChanged<double?> onChanged;

  const _NumberInput({
    this.value,
    required this.placeholder,
    this.isInteger = false,
    required this.onChanged,
  });

  @override
  State<_NumberInput> createState() => _NumberInputState();
}

class _NumberInputState extends State<_NumberInput> {
  late final TextEditingController _ctrl;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.value == null
          ? ''
          : widget.isInteger
              ? widget.value!.toInt().toString()
              : widget.value!.toStringAsFixed(widget.value! % 1 == 0 ? 0 : 1),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: TextField(
        controller: _ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
        decoration: InputDecoration(
          hintText: widget.placeholder,
          hintStyle: const TextStyle(color: AppTheme.textTertiary, fontSize: 13),
          filled: true,
          fillColor: _focused
              ? AppTheme.accentPurple.withOpacity(0.1)
              : AppTheme.surface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: _focused ? AppTheme.accentPurple : AppTheme.border,
              width: _focused ? 1.5 : 0.5,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppTheme.border, width: 0.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide:
                const BorderSide(color: AppTheme.accentPurple, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          isDense: true,
        ),
        onChanged: (v) {
          final parsed = double.tryParse(v);
          widget.onChanged(parsed);
        },
      ),
    );
  }
}
