// ================================================================
// src/analytics/analytics.service.ts
// ================================================================

import { Injectable } from '@nestjs/common';
import { DataSource } from 'typeorm';

export interface VolumeSeries {
  date: string;
  totalVolumeKg: number;
  workoutCount: number;
}

export interface ExerciseProgress {
  date: string;
  maxWeightKg: number;
  maxReps: number;
  estimated1RM: number;
}

export interface MuscleDistribution {
  muscle: string;
  volumeKg: number;
  percentage: number;
  workoutCount: number;
}

export interface AnalyticsSummary {
  totalWorkouts: number;
  totalVolumeKg: number;
  avgSessionDurationMins: number;
  currentStreak: number;
  longestStreak: number;
  mostTrainedMuscle: string;
  weeklyWorkouts: number;
  monthlyVolumeTrend: number; // % vs previous month
}

@Injectable()
export class AnalyticsService {
  constructor(private readonly dataSource: DataSource) {}

  // ── Summary ──────────────────────────────────────────────

  async getSummary(userId: string): Promise<AnalyticsSummary> {
    const [totals, streak, weekly, trend] = await Promise.all([
      this._getTotals(userId),
      this._getStreak(userId),
      this._getWeeklyWorkouts(userId),
      this._getMonthlyVolumeTrend(userId),
    ]);

    return {
      totalWorkouts: totals.totalWorkouts,
      totalVolumeKg: Math.round(totals.totalVolumeKg * 100) / 100,
      avgSessionDurationMins: Math.round(totals.avgDurationSecs / 60),
      currentStreak: streak.currentStreak,
      longestStreak: streak.longestStreak,
      mostTrainedMuscle: await this._getMostTrainedMuscle(userId),
      weeklyWorkouts: weekly,
      monthlyVolumeTrend: trend,
    };
  }

  private async _getTotals(userId: string) {
    const result = await this.dataSource.query(`
      SELECT
        COUNT(*) AS "totalWorkouts",
        COALESCE(SUM(total_volume_kg), 0) AS "totalVolumeKg",
        COALESCE(AVG(EXTRACT(EPOCH FROM (finished_at - started_at))), 0) AS "avgDurationSecs"
      FROM workouts
      WHERE user_id = $1 AND is_completed = true
    `, [userId]);
    return result[0];
  }

  private async _getStreak(userId: string) {
    const result = await this.dataSource.query(`
      SELECT current_streak, longest_streak
      FROM user_streaks WHERE user_id = $1
    `, [userId]);
    return result[0] ?? { currentStreak: 0, longestStreak: 0 };
  }

  private async _getWeeklyWorkouts(userId: string): Promise<number> {
    const result = await this.dataSource.query(`
      SELECT COUNT(*) AS count FROM workouts
      WHERE user_id = $1 AND is_completed = true
        AND started_at >= NOW() - INTERVAL '7 days'
    `, [userId]);
    return parseInt(result[0]?.count ?? '0');
  }

  private async _getMonthlyVolumeTrend(userId: string): Promise<number> {
    const result = await this.dataSource.query(`
      SELECT
        SUM(CASE WHEN started_at >= NOW() - INTERVAL '30 days' THEN total_volume_kg ELSE 0 END) AS current_month,
        SUM(CASE WHEN started_at >= NOW() - INTERVAL '60 days' AND started_at < NOW() - INTERVAL '30 days' THEN total_volume_kg ELSE 0 END) AS prev_month
      FROM workouts
      WHERE user_id = $1 AND is_completed = true
    `, [userId]);

    const { current_month, prev_month } = result[0];
    if (!prev_month || prev_month === 0) return 0;
    return Math.round(((current_month - prev_month) / prev_month) * 100);
  }

  private async _getMostTrainedMuscle(userId: string): Promise<string> {
    const result = await this.dataSource.query(`
      SELECT e.primary_muscle, COUNT(*) AS count
      FROM workout_exercises we
      JOIN workouts w ON we.workout_id = w.id
      JOIN exercises e ON we.exercise_id = e.id
      WHERE w.user_id = $1 AND w.is_completed = true
        AND w.started_at >= NOW() - INTERVAL '30 days'
      GROUP BY e.primary_muscle
      ORDER BY count DESC
      LIMIT 1
    `, [userId]);
    return result[0]?.primary_muscle ?? 'N/A';
  }

  // ── Volume Over Time ─────────────────────────────────────

  async getVolumeSeries(userId: string, days: number = 30): Promise<VolumeSeries[]> {
    const rows = await this.dataSource.query(`
      SELECT
        DATE(started_at) AS date,
        SUM(total_volume_kg) AS "totalVolumeKg",
        COUNT(*) AS "workoutCount"
      FROM workouts
      WHERE user_id = $1 AND is_completed = true
        AND started_at >= NOW() - INTERVAL '${days} days'
      GROUP BY DATE(started_at)
      ORDER BY date ASC
    `, [userId]);

    return rows.map((r: any) => ({
      date: r.date,
      totalVolumeKg: parseFloat(r.totalVolumeKg),
      workoutCount: parseInt(r.workoutCount),
    }));
  }

  // ── Exercise Progression ─────────────────────────────────

  async getExerciseProgress(
    userId: string,
    exerciseId: string,
    days: number = 90,
  ): Promise<ExerciseProgress[]> {
    const rows = await this.dataSource.query(`
      SELECT
        DATE(w.started_at) AS date,
        MAX(s.weight_kg) AS "maxWeightKg",
        MAX(s.reps) AS "maxReps"
      FROM sets s
      JOIN workout_exercises we ON s.workout_exercise_id = we.id
      JOIN workouts w ON we.workout_id = w.id
      WHERE w.user_id = $1
        AND we.exercise_id = $2
        AND w.is_completed = true
        AND s.is_completed = true
        AND s.set_type = 'normal'
        AND w.started_at >= NOW() - INTERVAL '${days} days'
      GROUP BY DATE(w.started_at)
      ORDER BY date ASC
    `, [userId, exerciseId]);

    return rows.map((r: any) => ({
      date: r.date,
      maxWeightKg: parseFloat(r.maxWeightKg),
      maxReps: parseInt(r.maxReps),
      estimated1RM: this._epley1RM(parseFloat(r.maxWeightKg), parseInt(r.maxReps)),
    }));
  }

  // Epley formula: weight × (1 + reps/30)
  private _epley1RM(weight: number, reps: number): number {
    if (reps === 1) return weight;
    return Math.round(weight * (1 + reps / 30) * 100) / 100;
  }

  // ── Muscle Distribution ──────────────────────────────────

  async getMuscleDistribution(
    userId: string,
    days: number = 30,
  ): Promise<MuscleDistribution[]> {
    const rows = await this.dataSource.query(`
      SELECT
        e.primary_muscle AS muscle,
        SUM(s.weight_kg * s.reps) AS volume_kg,
        COUNT(DISTINCT w.id) AS workout_count
      FROM sets s
      JOIN workout_exercises we ON s.workout_exercise_id = we.id
      JOIN workouts w ON we.workout_id = w.id
      JOIN exercises e ON we.exercise_id = e.id
      WHERE w.user_id = $1
        AND w.is_completed = true
        AND s.is_completed = true
        AND w.started_at >= NOW() - INTERVAL '${days} days'
      GROUP BY e.primary_muscle
      ORDER BY volume_kg DESC
    `, [userId]);

    const total = rows.reduce((sum: number, r: any) => sum + parseFloat(r.volume_kg), 0);

    return rows.map((r: any) => ({
      muscle: r.muscle,
      volumeKg: Math.round(parseFloat(r.volume_kg) * 100) / 100,
      percentage: total > 0 ? Math.round((parseFloat(r.volume_kg) / total) * 100) : 0,
      workoutCount: parseInt(r.workout_count),
    }));
  }

  // ── Personal Records ─────────────────────────────────────

  async getPersonalRecords(userId: string, exerciseId?: string) {
    const qb = this.dataSource
      .createQueryBuilder()
      .select(['pr.*', 'e.name AS exercise_name', 'e.primary_muscle'])
      .from('personal_records', 'pr')
      .join('exercises', 'e', 'e.id = pr.exercise_id')
      .where('pr.user_id = :userId', { userId })
      .orderBy('pr.achieved_at', 'DESC');

    if (exerciseId) qb.andWhere('pr.exercise_id = :exerciseId', { exerciseId });

    return qb.getRawMany();
  }

  // ── AI Insights (Premium) ────────────────────────────────

  async generateInsights(userId: string): Promise<string[]> {
    const [summary, volume, muscles] = await Promise.all([
      this.getSummary(userId),
      this.getVolumeSeries(userId, 30),
      this.getMuscleDistribution(userId, 30),
    ]);

    const insights: string[] = [];

    // Frequency insight
    if (summary.weeklyWorkouts < 3) {
      insights.push('You\'re averaging fewer than 3 sessions/week. Aim for 4+ for optimal progress.');
    } else if (summary.weeklyWorkouts >= 5) {
      insights.push(`Crushing it with ${summary.weeklyWorkouts} sessions this week! Make sure recovery is a priority.`);
    }

    // Volume trend
    if (summary.monthlyVolumeTrend > 10) {
      insights.push(`Volume up ${summary.monthlyVolumeTrend}% vs last month — excellent progressive overload!`);
    } else if (summary.monthlyVolumeTrend < -10) {
      insights.push('Volume down vs last month — consider adding a set or increasing weight on key lifts.');
    }

    // Muscle balance
    const legVolume = muscles.find(m => m.muscle === 'Quadriceps')?.percentage ?? 0;
    const pushVolume = muscles.find(m => m.muscle === 'Chest')?.percentage ?? 0;
    if (legVolume < 20) {
      insights.push('Leg volume is low relative to upper body. Don\'t skip leg day!');
    }

    // Streak
    if (summary.currentStreak >= 7) {
      insights.push(`${summary.currentStreak}-day streak! Consistency is the #1 driver of results.`);
    }

    return insights;
  }
}
