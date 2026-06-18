import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'database.g.dart';

// ── Table Definitions ─────────────────────────────────────────

class ExercisesTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get primaryMuscle => text()();
  TextColumn get secondaryMuscles => text().withDefault(const Constant('[]'))(); // JSON array
  TextColumn get equipment => text().nullable()();
  TextColumn get exerciseType => text().withDefault(const Constant('weight_reps'))();
  TextColumn get instructions => text().nullable()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class WorkoutsTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get templateId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  RealColumn get totalVolumeKg => real().withDefault(const Constant(0.0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class WorkoutExercisesTable extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId => text().references(WorkoutsTable, #id)();
  TextColumn get exerciseId => text().references(ExercisesTable, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get supersetGroup => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SetsTable extends Table {
  TextColumn get id => text()();
  TextColumn get workoutExerciseId => text().references(WorkoutExercisesTable, #id)();
  IntColumn get setNumber => integer()();
  TextColumn get setType => text().withDefault(const Constant('normal'))(); // warmup|normal|drop|failure
  RealColumn get weightKg => real().nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSecs => integer().nullable()();
  RealColumn get distanceKm => real().nullable()();
  RealColumn get rpe => real().nullable()(); // 6.0-10.0
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  BoolColumn get isPr => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get loggedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class PersonalRecordsTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get exerciseId => text().references(ExercisesTable, #id)();
  TextColumn get recordType => text()(); // max_weight|max_reps|max_volume|max_1rm
  RealColumn get value => real()();
  TextColumn get setId => text().nullable()();
  TextColumn get workoutId => text().nullable()();
  DateTimeColumn get achievedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class WorkoutTemplatesTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

class BodyMeasurementsTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get bodyFatPct => real().nullable()();
  RealColumn get chestCm => real().nullable()();
  RealColumn get waistCm => real().nullable()();
  RealColumn get hipsCm => real().nullable()();
  RealColumn get bicepCm => real().nullable()();
  RealColumn get thighCm => real().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get measuredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Database ──────────────────────────────────────────────────

@DriftDatabase(tables: [
  ExercisesTable,
  WorkoutsTable,
  WorkoutExercisesTable,
  SetsTable,
  PersonalRecordsTable,
  WorkoutTemplatesTable,
  BodyMeasurementsTable,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Singleton
  static final AppDatabase instance = AppDatabase._internal();
  AppDatabase._internal() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  Future<void> init() async {
    // Seed built-in exercises on first run
    final count = await (select(exercisesTable)..limit(1)).get();
    if (count.isEmpty) {
      await _seedExercises();
    }
  }

  Future<void> _seedExercises() async {
    await batch((b) {
      b.insertAllOnConflictUpdate(exercisesTable, _builtinExercises());
    });
  }

  List<ExercisesTableCompanion> _builtinExercises() => [
    const ExercisesTableCompanion(
      id: Value('00000000-0000-0000-0000-000000000001'),
      name: Value('Bench Press (Barbell)'),
      category: Value('Chest'),
      primaryMuscle: Value('Chest'),
      secondaryMuscles: Value('["Triceps","Front Deltoids"]'),
      equipment: Value('Barbell'),
      exerciseType: Value('weight_reps'),
    ),
    const ExercisesTableCompanion(
      id: Value('00000000-0000-0000-0000-000000000020'),
      name: Value('Squat (Barbell)'),
      category: Value('Legs'),
      primaryMuscle: Value('Quadriceps'),
      secondaryMuscles: Value('["Glutes","Hamstrings","Core"]'),
      equipment: Value('Barbell'),
      exerciseType: Value('weight_reps'),
    ),
    const ExercisesTableCompanion(
      id: Value('00000000-0000-0000-0000-000000000010'),
      name: Value('Deadlift (Conventional)'),
      category: Value('Back'),
      primaryMuscle: Value('Lower Back'),
      secondaryMuscles: Value('["Hamstrings","Glutes","Traps"]'),
      equipment: Value('Barbell'),
      exerciseType: Value('weight_reps'),
    ),
    // ... (full seed data in exercises.json asset)
  ];

  // ── Workout Queries ─────────────────────────────────────────

  Stream<List<WorkoutsTableData>> watchRecentWorkouts({int limit = 20}) {
    return (select(workoutsTable)
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(limit))
        .watch();
  }

  Future<WorkoutsTableData?> getActiveWorkout(String userId) {
    return (select(workoutsTable)
      ..where((t) => t.userId.equals(userId) & t.isCompleted.equals(false))
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(1))
        .getSingleOrNull();
  }

  Future<List<WorkoutsTableData>> getUnsyncedWorkouts(String userId) {
    return (select(workoutsTable)
      ..where((t) => t.userId.equals(userId) & t.isSynced.equals(false) & t.isCompleted.equals(true)))
        .get();
  }

  // ── PR Detection ────────────────────────────────────────────

  Future<PersonalRecordsTableData?> getCurrentPR(String userId, String exerciseId, String recordType) {
    return (select(personalRecordsTable)
      ..where((t) =>
        t.userId.equals(userId) &
        t.exerciseId.equals(exerciseId) &
        t.recordType.equals(recordType)))
        .getSingleOrNull();
  }

  // Epley 1RM formula
  static double estimated1RM(double weightKg, int reps) {
    if (reps == 1) return weightKg;
    return weightKg * (1.0 + reps / 30.0);
  }

  // ── Analytics Queries ───────────────────────────────────────

  Future<Map<String, double>> getMuscleVolumeDistribution(String userId, {int days = 30}) async {
    // Raw SQL for aggregation
    final results = await customSelect(
      '''
      SELECT e.primary_muscle, SUM(s.weight_kg * s.reps) as volume
      FROM sets s
      JOIN workout_exercises we ON s.workout_exercise_id = we.id
      JOIN workouts w ON we.workout_id = w.id
      JOIN exercises_table e ON we.exercise_id = e.id
      WHERE w.user_id = ? AND w.started_at >= datetime('now', '-$days days')
      GROUP BY e.primary_muscle
      ''',
      variables: [Variable(userId)],
    ).get();

    final Map<String, double> distribution = {};
    for (final row in results) {
      distribution[row.read<String>('primary_muscle')] =
          row.read<double?>('volume') ?? 0.0;
    }
    return distribution;
  }

  Future<List<Map<String, dynamic>>> getExerciseProgress(
    String userId,
    String exerciseId, {
    int days = 90,
  }) async {
    final results = await customSelect(
      '''
      SELECT w.started_at, MAX(s.weight_kg) as max_weight, MAX(s.reps) as max_reps
      FROM sets s
      JOIN workout_exercises we ON s.workout_exercise_id = we.id
      JOIN workouts w ON we.workout_id = w.id
      WHERE w.user_id = ? AND we.exercise_id = ?
        AND w.started_at >= datetime('now', '-$days days')
        AND s.is_completed = 1
      GROUP BY date(w.started_at)
      ORDER BY w.started_at ASC
      ''',
      variables: [Variable(userId), Variable(exerciseId)],
    ).get();

    return results.map((r) => {
      'date': r.read<DateTime>('started_at'),
      'maxWeight': r.read<double?>('max_weight'),
      'maxReps': r.read<int?>('max_reps'),
    }).toList();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'fitforge.sqlite'));
    return driftDatabase(path: file.path);
  });
}
