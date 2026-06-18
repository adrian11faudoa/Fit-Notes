// lib/features/workout/providers/dashboard_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';

// ── Models ─────────────────────────────────────────────────────

class VolumeSeries {
  final DateTime date;
  final double volumeKg;
  final int workoutCount;

  const VolumeSeries({
    required this.date,
    required this.volumeKg,
    required this.workoutCount,
  });

  factory VolumeSeries.fromJson(Map<String, dynamic> j) => VolumeSeries(
        date: DateTime.parse(j['date'] as String),
        volumeKg: (j['totalVolumeKg'] as num).toDouble(),
        workoutCount: j['workoutCount'] as int,
      );
}

class RecentWorkout {
  final String id;
  final String name;
  final DateTime startedAt;
  final int? durationSecs;
  final double totalVolumeKg;
  final String? primaryMuscle;

  const RecentWorkout({
    required this.id,
    required this.name,
    required this.startedAt,
    this.durationSecs,
    required this.totalVolumeKg,
    this.primaryMuscle,
  });

  factory RecentWorkout.fromJson(Map<String, dynamic> j) => RecentWorkout(
        id: j['id'] as String,
        name: j['name'] as String,
        startedAt: DateTime.parse(j['startedAt'] as String),
        durationSecs: j['durationSecs'] as int?,
        totalVolumeKg: (j['totalVolumeKg'] as num).toDouble(),
        primaryMuscle: j['primaryMuscle'] as String?,
      );

  String get durationFormatted {
    if (durationSecs == null) return '—';
    final m = durationSecs! ~/ 60;
    final h = m ~/ 60;
    final rem = m % 60;
    return h > 0 ? '${h}h ${rem}m' : '${m}m';
  }

  String get volumeFormatted {
    final lbs = totalVolumeKg * 2.205;
    if (lbs >= 1000) return '${(lbs / 1000).toStringAsFixed(1)}k';
    return lbs.toStringAsFixed(0);
  }

  String get relativeDate {
    final now = DateTime.now();
    final diff = now.difference(startedAt);
    if (diff.inHours < 24 && now.day == startedAt.day) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return '${startedAt.day}/${startedAt.month}';
  }
}

class DashboardSummary {
  final int currentStreak;
  final int longestStreak;
  final int weeklyWorkouts;
  final double weeklyVolumeKg;
  final int monthlyVolumeTrend;
  final int avgSessionDurationMins;
  final String topPrExercise;
  final String topPrValue;
  final List<VolumeSeries> volumeSeries;
  final List<RecentWorkout> recentWorkouts;

  const DashboardSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.weeklyWorkouts,
    required this.weeklyVolumeKg,
    required this.monthlyVolumeTrend,
    required this.avgSessionDurationMins,
    required this.topPrExercise,
    required this.topPrValue,
    required this.volumeSeries,
    required this.recentWorkouts,
  });

  String get weeklyVolumeFormatted {
    final lbs = weeklyVolumeKg * 2.205;
    if (lbs >= 1000) return '${(lbs / 1000).toStringAsFixed(1)}k';
    return lbs.toStringAsFixed(0);
  }

  String get avgSessionDurationFormatted {
    final h = avgSessionDurationMins ~/ 60;
    final m = avgSessionDurationMins % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${avgSessionDurationMins}m';
  }
}

// ── Provider ───────────────────────────────────────────────────
final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((ref) async {
  final api = ref.watch(apiClientProvider);

  // Parallel fetch — summary + volume series + recent workouts
  final results = await Future.wait([
    api.dio.get('/analytics/summary'),
    api.dio.get('/analytics/volume', queryParameters: {'days': 7}),
    api.dio.get('/workouts', queryParameters: {'limit': 5, 'isCompleted': true}),
  ]);

  final summary = results[0].data as Map<String, dynamic>;
  final volumeData = results[1].data as Map<String, dynamic>;
  final workoutsData = results[2].data as Map<String, dynamic>;

  final volumeSeries = (volumeData['series'] as List)
      .map((e) => VolumeSeries.fromJson(e as Map<String, dynamic>))
      .toList();

  final recentWorkouts = (workoutsData['workouts'] as List)
      .map((e) => RecentWorkout.fromJson(e as Map<String, dynamic>))
      .toList();

  return DashboardSummary(
    currentStreak: summary['currentStreak'] as int,
    longestStreak: summary['longestStreak'] as int,
    weeklyWorkouts: summary['weeklyWorkouts'] as int,
    weeklyVolumeKg: (summary['totalVolumeKg'] as num).toDouble(),
    monthlyVolumeTrend: summary['monthlyVolumeTrend'] as int,
    avgSessionDurationMins: summary['avgSessionDurationMins'] as int,
    topPrExercise: summary['mostTrainedMuscle'] as String? ?? '—',
    topPrValue: '—',
    volumeSeries: volumeSeries,
    recentWorkouts: recentWorkouts,
  );
});
