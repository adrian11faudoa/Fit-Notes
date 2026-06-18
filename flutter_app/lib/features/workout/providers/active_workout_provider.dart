// lib/features/workout/providers/active_workout_provider.dart
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/services.dart';

import '../../../core/storage/database.dart';
import '../../exercises/domain/entities/exercise.dart';

const _uuid = Uuid();

// ── Set State ─────────────────────────────────────────────────
class SetState {
  final String id;
  final int setNumber;
  final String setType;  // warmup | normal | drop | failure
  final double? weightKg;
  final int? reps;
  final int? durationSecs;
  final double? rpe;
  final bool isCompleted;
  final bool isPr;
  final String? notes;

  const SetState({
    required this.id,
    required this.setNumber,
    this.setType = 'normal',
    this.weightKg,
    this.reps,
    this.durationSecs,
    this.rpe,
    this.isCompleted = false,
    this.isPr = false,
    this.notes,
  });

  double? get estimated1RM {
    if (weightKg == null || reps == null || reps! <= 0) return null;
    if (reps == 1) return weightKg;
    return weightKg! * (1 + reps! / 30.0);
  }

  double get volumeKg => (weightKg ?? 0) * (reps ?? 0);

  SetState copyWith({
    double? weightKg,
    int? reps,
    bool? isCompleted,
    bool? isPr,
    String? setType,
    double? rpe,
    String? notes,
  }) {
    return SetState(
      id: id,
      setNumber: setNumber,
      setType: setType ?? this.setType,
      weightKg: weightKg ?? this.weightKg,
      reps: reps ?? this.reps,
      durationSecs: durationSecs,
      rpe: rpe ?? this.rpe,
      isCompleted: isCompleted ?? this.isCompleted,
      isPr: isPr ?? this.isPr,
      notes: notes ?? this.notes,
    );
  }
}

// ── Workout Exercise State ─────────────────────────────────────
class WorkoutExerciseState {
  final String id;
  final Exercise exercise;
  final List<SetState> sets;
  final String? notes;
  final int? supersetGroup;

  const WorkoutExerciseState({
    required this.id,
    required this.exercise,
    required this.sets,
    this.notes,
    this.supersetGroup,
  });

  double get totalVolume =>
      sets.where((s) => s.isCompleted).fold(0, (sum, s) => sum + s.volumeKg);

  int get completedSets => sets.where((s) => s.isCompleted).length;

  WorkoutExerciseState copyWith({List<SetState>? sets, String? notes}) {
    return WorkoutExerciseState(
      id: id,
      exercise: exercise,
      sets: sets ?? this.sets,
      notes: notes ?? this.notes,
      supersetGroup: supersetGroup,
    );
  }
}

// ── Active Workout State ───────────────────────────────────────
class ActiveWorkout {
  final String id;
  final String name;
  final DateTime startedAt;
  final List<WorkoutExerciseState> exercises;
  final String? notes;
  final bool isActive;

  const ActiveWorkout({
    required this.id,
    required this.name,
    required this.startedAt,
    this.exercises = const [],
    this.notes,
    this.isActive = true,
  });

  double get totalVolumeKg =>
      exercises.fold(0, (sum, we) => sum + we.totalVolume);

  String get totalVolumeFormatted {
    final lbs = totalVolumeKg * 2.205;
    if (lbs >= 1000) return '${(lbs / 1000).toStringAsFixed(1)}k';
    return lbs.toStringAsFixed(0);
  }

  int get totalSets =>
      exercises.fold(0, (sum, we) => sum + we.sets.length);

  int get completedSets =>
      exercises.fold(0, (sum, we) => sum + we.completedSets);

  ActiveWorkout copyWith({
    List<WorkoutExerciseState>? exercises,
    String? notes,
    bool? isActive,
  }) {
    return ActiveWorkout(
      id: id,
      name: name,
      startedAt: startedAt,
      exercises: exercises ?? this.exercises,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
    );
  }
}

// ── PR Detection ───────────────────────────────────────────────
class NewPR {
  final String exerciseName;
  final String recordType;
  final double value;
  final double? previousValue;

  const NewPR({
    required this.exerciseName,
    required this.recordType,
    required this.value,
    this.previousValue,
  });
}

// ── Rest Timer ─────────────────────────────────────────────────
class RestTimerState {
  final bool isActive;
  final int remainingSecs;
  final int totalSecs;

  const RestTimerState({
    this.isActive = false,
    this.remainingSecs = 90,
    this.totalSecs = 90,
  });

  double get progress =>
      totalSecs > 0 ? 1 - remainingSecs / totalSecs : 0;

  String get formatted {
    final m = remainingSecs ~/ 60;
    final s = remainingSecs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class RestTimerNotifier extends StateNotifier<RestTimerState> {
  Timer? _timer;

  RestTimerNotifier() : super(const RestTimerState());

  void start({int seconds = 90}) {
    _timer?.cancel();
    state = RestTimerState(isActive: true, remainingSecs: seconds, totalSecs: seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.remainingSecs <= 0) {
        _timer?.cancel();
        state = state.copyWith(isActive: false);
        HapticFeedback.heavyImpact();
      } else {
        state = RestTimerState(
          isActive: true,
          remainingSecs: state.remainingSecs - 1,
          totalSecs: state.totalSecs,
        );
      }
    });
  }

  void reset() => start(seconds: state.totalSecs);
  void skip() {
    _timer?.cancel();
    state = const RestTimerState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

// ── Active Workout Notifier ────────────────────────────────────
class ActiveWorkoutNotifier extends StateNotifier<ActiveWorkout> {
  final AppDatabase _db;
  final RestTimerNotifier _restTimer;
  Timer? _autoSaveTimer;

  ActiveWorkoutNotifier(this._db, this._restTimer)
      : super(ActiveWorkout(
          id: _uuid.v4(),
          name: 'New Workout',
          startedAt: DateTime.now(),
        )) {
    _startAutoSave();
  }

  void _startAutoSave() {
    _autoSaveTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _saveToLocal(),
    );
  }

  // ── Workout management ───────────────────────────────────────
  void startWorkout(String name, {String? templateId}) {
    state = ActiveWorkout(
      id: _uuid.v4(),
      name: name,
      startedAt: DateTime.now(),
    );
  }

  void addExercise(Exercise exercise) {
    // Create default sets based on exercise history (simplified: 3 sets)
    final sets = List.generate(
      3,
      (i) => SetState(
        id: _uuid.v4(),
        setNumber: i + 1,
        setType: i == 0 && exercise.exerciseType == 'weight_reps' ? 'warmup' : 'normal',
        weightKg: null,
        reps: null,
      ),
    );

    final we = WorkoutExerciseState(
      id: _uuid.v4(),
      exercise: exercise,
      sets: sets,
    );

    state = state.copyWith(exercises: [...state.exercises, we]);
  }

  void removeExercise(int index) {
    final updated = [...state.exercises];
    updated.removeAt(index);
    state = state.copyWith(exercises: updated);
  }

  void addSet(int exerciseIndex) {
    HapticFeedback.lightImpact();
    final exercises = [...state.exercises];
    final we = exercises[exerciseIndex];
    final lastSet = we.sets.isNotEmpty ? we.sets.last : null;

    final newSet = SetState(
      id: _uuid.v4(),
      setNumber: we.sets.length + 1,
      weightKg: lastSet?.weightKg,
      reps: lastSet?.reps,
    );

    exercises[exerciseIndex] = we.copyWith(sets: [...we.sets, newSet]);
    state = state.copyWith(exercises: exercises);
  }

  void updateSet(int exerciseIndex, int setIndex, {
    double? weightKg,
    int? reps,
    bool? isCompleted,
    String? setType,
    double? rpe,
  }) {
    final exercises = [...state.exercises];
    final we = exercises[exerciseIndex];
    final sets = [...we.sets];
    final set = sets[setIndex];

    sets[setIndex] = set.copyWith(
      weightKg: weightKg,
      reps: reps,
      isCompleted: isCompleted,
      setType: setType,
      rpe: rpe,
    );

    if (isCompleted == true) {
      _restTimer.start();
      HapticFeedback.mediumImpact();
    }

    exercises[exerciseIndex] = we.copyWith(sets: sets);
    state = state.copyWith(exercises: exercises);
  }

  // ── Finish workout ────────────────────────────────────────────
  Future<void> finishWorkout() async {
    _autoSaveTimer?.cancel();
    state = state.copyWith(isActive: false);
    await _saveToLocal();
    // Sync will happen in background via SyncService
  }

  void discardWorkout() {
    _autoSaveTimer?.cancel();
    state = ActiveWorkout(
      id: _uuid.v4(),
      name: 'New Workout',
      startedAt: DateTime.now(),
    );
  }

  // ── Local persistence ─────────────────────────────────────────
  Future<void> _saveToLocal() async {
    // Persist current workout state to SQLite
    // (Implementation would use AppDatabase drift queries)
    // Auto-save keeps data safe if app crashes during workout
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    super.dispose();
  }
}

// ── Providers ─────────────────────────────────────────────────
final restTimerProvider = StateNotifierProvider<RestTimerNotifier, RestTimerState>(
  (ref) => RestTimerNotifier(),
);

final activeWorkoutProvider =
    StateNotifierProvider<ActiveWorkoutNotifier, ActiveWorkout>((ref) {
  return ActiveWorkoutNotifier(
    AppDatabase.instance,
    ref.watch(restTimerProvider.notifier),
  );
});

final newPrProvider = StateProvider<NewPR?>((ref) => null);
