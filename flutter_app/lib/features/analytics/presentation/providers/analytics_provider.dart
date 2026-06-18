// lib/features/analytics/presentation/providers/analytics_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';

// ── Models ─────────────────────────────────────────────────────

class AnalyticsSummaryData {
  final int totalWorkouts;
  final double totalVolumeKg;
  final int avgSessionDurationMins;
  final int currentStreak;
  final int longestStreak;
  final int weeklyWorkouts;
  final int monthlyVolumeTrend;
  final String mostTrainedMuscle;

  const AnalyticsSummaryData({
    required this.totalWorkouts,
    required this.totalVolumeKg,
    required this.avgSessionDurationMins,
    required this.currentStreak,
    required this.longestStreak,
    required this.weeklyWorkouts,
    required this.monthlyVolumeTrend,
    required this.mostTrainedMuscle,
  });

  factory AnalyticsSummaryData.fromJson(Map<String, dynamic> j) =>
      AnalyticsSummaryData(
        totalWorkouts: j['totalWorkouts'] as int,
        totalVolumeKg: (j['totalVolumeKg'] as num).toDouble(),
        avgSessionDurationMins: j['avgSessionDurationMins'] as int,
        currentStreak: j['currentStreak'] as int,
        longestStreak: j['longestStreak'] as int,
        weeklyWorkouts: j['weeklyWorkouts'] as int,
        monthlyVolumeTrend: j['monthlyVolumeTrend'] as int,
        mostTrainedMuscle: j['mostTrainedMuscle'] as String? ?? '—',
      );

  String get totalVolumeFormatted {
    final lbs = totalVolumeKg * 2.205;
    if (lbs >= 1000000) return '${(lbs / 1000000).toStringAsFixed(1)}M';
    if (lbs >= 1000) return '${(lbs / 1000).toStringAsFixed(0)}k';
    return lbs.toStringAsFixed(0);
  }
}

class VolumePoint {
  final DateTime date;
  final double volumeKg;
  final int workoutCount;

  const VolumePoint({
    required this.date,
    required this.volumeKg,
    required this.workoutCount,
  });

  factory VolumePoint.fromJson(Map<String, dynamic> j) => VolumePoint(
        date: DateTime.parse(j['date'] as String),
        volumeKg: (j['totalVolumeKg'] as num).toDouble(),
        workoutCount: j['workoutCount'] as int,
      );
}

class MuscleData {
  final String muscle;
  final double volumeKg;
  final int percentage;
  final int workoutCount;

  const MuscleData({
    required this.muscle,
    required this.volumeKg,
    required this.percentage,
    required this.workoutCount,
  });

  factory MuscleData.fromJson(Map<String, dynamic> j) => MuscleData(
        muscle: j['muscle'] as String,
        volumeKg: (j['volumeKg'] as num).toDouble(),
        percentage: j['percentage'] as int,
        workoutCount: j['workoutCount'] as int,
      );
}

class PRRecord {
  final String exerciseName;
  final String recordType;
  final double value;
  final DateTime achievedAt;

  const PRRecord({
    required this.exerciseName,
    required this.recordType,
    required this.value,
    required this.achievedAt,
  });

  factory PRRecord.fromJson(Map<String, dynamic> j) => PRRecord(
        exerciseName: j['exercise_name'] as String? ?? j['exerciseName'] as String,
        recordType: j['record_type'] as String? ?? j['recordType'] as String,
        value: (j['value'] as num).toDouble(),
        achievedAt: DateTime.parse(
            j['achieved_at'] as String? ?? j['achievedAt'] as String),
      );

  String get valueFormatted {
    if (recordType == 'max_reps') return '${value.toInt()} reps';
    final lbs = value * 2.205;
    return '${lbs.toStringAsFixed(0)} lbs';
  }

  String get dateFormatted {
    return '${achievedAt.day}/${achievedAt.month}/${achievedAt.year}';
  }
}

// ── Providers ──────────────────────────────────────────────────

final analyticsSummaryProvider =
    FutureProvider.autoDispose<AnalyticsSummaryData>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('/analytics/summary');
  return AnalyticsSummaryData.fromJson(res.data as Map<String, dynamic>);
});

final analyticsVolumeProvider =
    FutureProvider.autoDispose.family<List<VolumePoint>, int>((ref, days) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio
      .get('/analytics/volume', queryParameters: {'days': days});
  return (res.data['series'] as List)
      .map((e) => VolumePoint.fromJson(e as Map<String, dynamic>))
      .toList();
});

final analyticsMusclesProvider =
    FutureProvider.autoDispose.family<List<MuscleData>, int>((ref, days) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio
      .get('/analytics/muscles', queryParameters: {'days': days});
  return (res.data['distribution'] as List)
      .map((e) => MuscleData.fromJson(e as Map<String, dynamic>))
      .toList();
});

final analyticsRecordsProvider =
    FutureProvider.autoDispose<List<PRRecord>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('/analytics/records');
  return (res.data as List)
      .map((e) => PRRecord.fromJson(e as Map<String, dynamic>))
      .toList();
});

final analyticsInsightsProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('/analytics/insights');
  return (res.data['insights'] as List).cast<String>();
});
