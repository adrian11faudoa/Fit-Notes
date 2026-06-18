// test/widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fitforge/core/theme/app_theme.dart';
import 'package:fitforge/features/auth/presentation/pages/login_page.dart';
import 'package:fitforge/features/workout/providers/active_workout_provider.dart';
import 'helpers/mock_providers.dart';

void main() {
  group('LoginPage', () {
    testWidgets('renders logo, email and password fields, login button', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: mockAuthOverrides,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const LoginPage(),
          ),
        ),
      );

      expect(find.text('FITFORGE'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('LOG IN'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('shows validation error when email is empty', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: mockAuthOverrides,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const LoginPage(),
          ),
        ),
      );

      await tester.tap(find.text('LOG IN'));
      await tester.pump();

      expect(find.text('Email required'), findsOneWidget);
    });

    testWidgets('shows validation error when password is too short', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: mockAuthOverrides,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const LoginPage(),
          ),
        ),
      );

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'test@example.com');
      await tester.enterText(fields.at(1), 'short');
      await tester.tap(find.text('LOG IN'));
      await tester.pump();

      expect(find.text('Min 8 characters'), findsOneWidget);
    });
  });

  group('ActiveWorkoutProvider', () {
    test('starts with empty exercises list', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final workout = container.read(activeWorkoutProvider);
      expect(workout.exercises, isEmpty);
      expect(workout.isActive, isTrue);
    });

    test('totalVolumeKg is 0 with no completed sets', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final workout = container.read(activeWorkoutProvider);
      expect(workout.totalVolumeKg, 0.0);
    });

    test('workout name can be updated', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(activeWorkoutProvider.notifier).startWorkout('Push Day');
      final workout = container.read(activeWorkoutProvider);
      expect(workout.name, 'Push Day');
    });
  });

  group('SetState', () {
    test('estimated1RM is null when weight or reps is null', () {
      const set = SetState(id: 'test', setNumber: 1);
      expect(set.estimated1RM, isNull);
    });

    test('estimated1RM uses Epley formula correctly', () {
      const set = SetState(
        id: 'test',
        setNumber: 1,
        weightKg: 100.0,
        reps: 5,
      );
      // Epley: 100 * (1 + 5/30) = 116.67
      expect(set.estimated1RM, closeTo(116.67, 0.1));
    });

    test('volumeKg calculates weight × reps', () {
      const set = SetState(
        id: 'test',
        setNumber: 1,
        weightKg: 80.0,
        reps: 10,
      );
      expect(set.volumeKg, 800.0);
    });

    test('volumeKg is 0 when weight is null', () {
      const set = SetState(id: 'test', setNumber: 1, reps: 10);
      expect(set.volumeKg, 0.0);
    });
  });

  group('RestTimerNotifier', () {
    test('starts with timer inactive', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(restTimerProvider);
      expect(state.isActive, isFalse);
    });

    test('starts countdown when start() called', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(restTimerProvider.notifier).start(seconds: 60);
      final state = container.read(restTimerProvider);
      expect(state.isActive, isTrue);
      expect(state.remainingSecs, 60);
      expect(state.totalSecs, 60);
    });

    test('formatted time shows mm:ss', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(restTimerProvider.notifier).start(seconds: 90);
      final state = container.read(restTimerProvider);
      expect(state.formatted, '01:30');
    });

    test('progress is between 0 and 1', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(restTimerProvider.notifier).start(seconds: 90);
      final state = container.read(restTimerProvider);
      expect(state.progress, greaterThanOrEqualTo(0.0));
      expect(state.progress, lessThanOrEqualTo(1.0));
    });
  });

  group('AppTheme', () {
    test('dark theme has correct background color', () {
      final theme = AppTheme.dark();
      expect(theme.scaffoldBackgroundColor, AppTheme.bg);
    });

    test('primary color is accent yellow', () {
      final theme = AppTheme.dark();
      expect(theme.colorScheme.primary, AppTheme.accent);
    });

    test('secondary color is electric purple', () {
      final theme = AppTheme.dark();
      expect(theme.colorScheme.secondary, AppTheme.accentPurple);
    });
  });
}
