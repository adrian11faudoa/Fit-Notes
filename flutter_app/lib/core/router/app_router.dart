// lib/core/router/app_router.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/workout/presentation/pages/active_workout_page.dart';
import '../../features/workout/presentation/pages/workout_summary_page.dart';
import '../../features/workout/presentation/pages/template_picker_page.dart';
import '../../features/exercises/presentation/pages/exercise_library_page.dart';
import '../../features/exercises/presentation/pages/exercise_detail_page.dart';
import '../../features/analytics/presentation/pages/analytics_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/subscription/presentation/pages/subscription_page.dart';
import '../../features/profile/presentation/pages/settings_page.dart';
import '../../features/profile/presentation/pages/measurements_page.dart';
import '../../features/profile/presentation/pages/personal_records_page.dart';
import '../shell/main_shell.dart';
import '../../features/auth/domain/providers/auth_provider.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/splash',
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final isAuthenticated = authState.isAuthenticated;
      final isOnAuth = state.matchedLocation.startsWith('/auth') ||
          state.matchedLocation == '/splash';

      if (!isAuthenticated && !isOnAuth) return '/auth/login';
      if (isAuthenticated && state.matchedLocation == '/auth/login') return '/home';
      if (isAuthenticated && state.matchedLocation == '/splash') return '/home';
      return null;
    },
    routes: [
      // ── Splash ───────────────────────────────────────────────
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashPage(),
      ),

      // ── Auth ─────────────────────────────────────────────────
      GoRoute(
        path: '/auth/login',
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (_, __) => const RegisterPage(),
      ),

      // ── Main Shell (bottom nav) ───────────────────────────────
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (_, __) => const NoTransitionPage(child: DashboardPage()),
          ),
          GoRoute(
            path: '/workout',
            pageBuilder: (_, __) => const NoTransitionPage(child: ActiveWorkoutPage()),
          ),
          GoRoute(
            path: '/library',
            pageBuilder: (_, __) => const NoTransitionPage(child: ExerciseLibraryPage()),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => ExerciseDetailPage(
                  exerciseId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/analytics',
            pageBuilder: (_, __) => const NoTransitionPage(child: AnalyticsPage()),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (_, __) => const NoTransitionPage(child: ProfilePage()),
          ),
        ],
      ),

      // ── Modal / Full-screen routes (outside shell) ─────────────
      GoRoute(
        path: '/workout/summary',
        builder: (_, __) => const WorkoutSummaryPage(),
      ),
      GoRoute(
        path: '/workout/templates',
        builder: (_, __) => const TemplatePickerPage(),
      ),
      GoRoute(
        path: '/profile/subscription',
        builder: (_, __) => const SubscriptionPage(),
      ),
      GoRoute(
        path: '/profile/settings',
        builder: (_, __) => const SettingsPage(),
      ),
      GoRoute(
        path: '/profile/measurements',
        builder: (_, __) => const MeasurementsPage(),
      ),
      GoRoute(
        path: '/profile/records',
        builder: (_, __) => const PersonalRecordsPage(),
      ),
    ],

    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Page not found: ${state.matchedLocation}'),
            TextButton(
              onPressed: () => context.go('/home'),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    ),
  );
});
