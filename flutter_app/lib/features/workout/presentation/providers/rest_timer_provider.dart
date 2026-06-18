// lib/features/workout/presentation/providers/rest_timer_provider.dart
// Re-exports from the main active_workout_provider.
// The RestTimerNotifier and restTimerProvider live in active_workout_provider.dart
// This file exists so active_workout_page.dart can import a dedicated path.

export '../../../workout/providers/active_workout_provider.dart'
    show
        RestTimerNotifier,
        RestTimerState,
        restTimerProvider,
        ActiveWorkout,
        ActiveWorkoutNotifier,
        activeWorkoutProvider,
        WorkoutExerciseState,
        SetState,
        NewPR,
        newPrProvider;
