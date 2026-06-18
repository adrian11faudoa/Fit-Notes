// ================================================================
// migrations/1700000000000-InitialSchema.ts
// Run with: npm run migration:run
// Revert with: npm run migration:revert
// ================================================================
import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitialSchema1700000000000 implements MigrationInterface {
  name = 'InitialSchema1700000000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "uuid-ossp"`);
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "pg_stat_statements"`);

    // ── Users ────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "users" (
        "id"                      UUID NOT NULL DEFAULT uuid_generate_v4(),
        "email"                   VARCHAR(255) UNIQUE,
        "display_name"            VARCHAR(100),
        "avatar_url"              TEXT,
        "auth_provider"           VARCHAR(20) NOT NULL DEFAULT 'email',
        "provider_id"             TEXT,
        "password_hash"           TEXT,
        "is_premium"              BOOLEAN NOT NULL DEFAULT FALSE,
        "subscription_tier"       VARCHAR(20) NOT NULL DEFAULT 'free',
        "subscription_expires_at" TIMESTAMPTZ,
        "revenuecat_user_id"      TEXT,
        "created_at"              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "updated_at"              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "deleted_at"              TIMESTAMPTZ,
        CONSTRAINT "pk_users" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_users_email" ON "users" ("email") WHERE "deleted_at" IS NULL`);
    await queryRunner.query(`CREATE INDEX "idx_users_provider" ON "users" ("auth_provider", "provider_id")`);
    await queryRunner.query(`CREATE INDEX "idx_users_revenuecat" ON "users" ("revenuecat_user_id") WHERE "revenuecat_user_id" IS NOT NULL`);

    // ── Refresh Tokens ────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "refresh_tokens" (
        "id"         UUID NOT NULL DEFAULT uuid_generate_v4(),
        "token"      TEXT NOT NULL,
        "user_id"    UUID NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "device_id"  TEXT NOT NULL,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_refresh_tokens" PRIMARY KEY ("id"),
        CONSTRAINT "uq_refresh_user_device" UNIQUE ("user_id", "device_id")
      )
    `);

    // ── Exercises ────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "exercises" (
        "id"                 UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"            UUID REFERENCES "users"("id") ON DELETE CASCADE,
        "name"               VARCHAR(150) NOT NULL,
        "category"           VARCHAR(50) NOT NULL,
        "primary_muscle"     VARCHAR(50) NOT NULL,
        "secondary_muscles"  TEXT[] NOT NULL DEFAULT '{}',
        "equipment"          VARCHAR(50),
        "exercise_type"      VARCHAR(30) NOT NULL DEFAULT 'weight_reps',
        "instructions"       TEXT,
        "image_url"          TEXT,
        "video_url"          TEXT,
        "is_custom"          BOOLEAN NOT NULL DEFAULT FALSE,
        "is_archived"        BOOLEAN NOT NULL DEFAULT FALSE,
        "created_at"         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_exercises" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_exercises_category" ON "exercises" ("category")`);
    await queryRunner.query(`CREATE INDEX "idx_exercises_muscle" ON "exercises" ("primary_muscle")`);
    await queryRunner.query(`CREATE INDEX "idx_exercises_user" ON "exercises" ("user_id") WHERE "user_id" IS NOT NULL`);
    await queryRunner.query(`CREATE INDEX "idx_exercises_name_search" ON "exercises" USING gin(to_tsvector('english', "name"))`);

    // ── Workout Templates ─────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "workout_templates" (
        "id"          UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"     UUID NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "name"        VARCHAR(100) NOT NULL,
        "description" TEXT,
        "is_archived" BOOLEAN NOT NULL DEFAULT FALSE,
        "sort_order"  INTEGER NOT NULL DEFAULT 0,
        "created_at"  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "updated_at"  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_workout_templates" PRIMARY KEY ("id")
      )
    `);

    // ── Workouts ─────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "workouts" (
        "id"               UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"          UUID NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "template_id"      UUID REFERENCES "workout_templates"("id"),
        "name"             VARCHAR(100) NOT NULL,
        "notes"            TEXT,
        "started_at"       TIMESTAMPTZ NOT NULL,
        "finished_at"      TIMESTAMPTZ,
        "total_volume_kg"  DECIMAL(10,2) NOT NULL DEFAULT 0,
        "is_completed"     BOOLEAN NOT NULL DEFAULT FALSE,
        "is_synced"        BOOLEAN NOT NULL DEFAULT FALSE,
        "created_at"       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "updated_at"       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "deleted_at"       TIMESTAMPTZ,
        CONSTRAINT "pk_workouts" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_workouts_user_date" ON "workouts" ("user_id", "started_at" DESC) WHERE "deleted_at" IS NULL`);
    await queryRunner.query(`CREATE INDEX "idx_workouts_unsynced" ON "workouts" ("user_id") WHERE "is_synced" = FALSE AND "is_completed" = TRUE`);

    // ── Workout Exercises ─────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "workout_exercises" (
        "id"              UUID NOT NULL DEFAULT uuid_generate_v4(),
        "workout_id"      UUID NOT NULL REFERENCES "workouts"("id") ON DELETE CASCADE,
        "exercise_id"     UUID NOT NULL REFERENCES "exercises"("id"),
        "sort_order"      INTEGER NOT NULL DEFAULT 0,
        "notes"           TEXT,
        "superset_group"  INTEGER,
        CONSTRAINT "pk_workout_exercises" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_we_workout" ON "workout_exercises" ("workout_id")`);

    // ── Sets ─────────────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "sets" (
        "id"                  UUID NOT NULL DEFAULT uuid_generate_v4(),
        "workout_exercise_id" UUID NOT NULL REFERENCES "workout_exercises"("id") ON DELETE CASCADE,
        "set_number"          INTEGER NOT NULL,
        "set_type"            VARCHAR(20) NOT NULL DEFAULT 'normal',
        "weight_kg"           DECIMAL(6,2),
        "reps"                INTEGER,
        "duration_secs"       INTEGER,
        "distance_km"         DECIMAL(7,3),
        "rpe"                 DECIMAL(3,1),
        "is_completed"        BOOLEAN NOT NULL DEFAULT FALSE,
        "is_pr"               BOOLEAN NOT NULL DEFAULT FALSE,
        "notes"               TEXT,
        "logged_at"           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_sets" PRIMARY KEY ("id"),
        CONSTRAINT "chk_rpe" CHECK ("rpe" IS NULL OR ("rpe" >= 6.0 AND "rpe" <= 10.0))
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_sets_workout_exercise" ON "sets" ("workout_exercise_id")`);

    // ── Personal Records ──────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "personal_records" (
        "id"           UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"      UUID NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "exercise_id"  UUID NOT NULL REFERENCES "exercises"("id"),
        "record_type"  VARCHAR(20) NOT NULL,
        "value"        DECIMAL(10,2) NOT NULL,
        "set_id"       UUID REFERENCES "sets"("id"),
        "workout_id"   UUID REFERENCES "workouts"("id"),
        "achieved_at"  TIMESTAMPTZ NOT NULL,
        "created_at"   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_personal_records" PRIMARY KEY ("id"),
        CONSTRAINT "uq_pr_user_exercise_type" UNIQUE ("user_id", "exercise_id", "record_type")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_prs_user" ON "personal_records" ("user_id", "exercise_id")`);

    // ── User Streaks ──────────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "user_streaks" (
        "id"                 UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"            UUID NOT NULL UNIQUE REFERENCES "users"("id") ON DELETE CASCADE,
        "current_streak"     INTEGER NOT NULL DEFAULT 0,
        "longest_streak"     INTEGER NOT NULL DEFAULT 0,
        "last_workout_date"  DATE,
        "updated_at"         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_user_streaks" PRIMARY KEY ("id")
      )
    `);

    // ── Body Measurements ─────────────────────────────────────
    await queryRunner.query(`
      CREATE TABLE "body_measurements" (
        "id"            UUID NOT NULL DEFAULT uuid_generate_v4(),
        "user_id"       UUID NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "weight_kg"     DECIMAL(5,2),
        "body_fat_pct"  DECIMAL(4,1),
        "chest_cm"      DECIMAL(5,1),
        "waist_cm"      DECIMAL(5,1),
        "hips_cm"       DECIMAL(5,1),
        "bicep_cm"      DECIMAL(5,1),
        "thigh_cm"      DECIMAL(5,1),
        "notes"         TEXT,
        "measured_at"   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        "created_at"    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        CONSTRAINT "pk_body_measurements" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(`CREATE INDEX "idx_measurements_user" ON "body_measurements" ("user_id", "measured_at" DESC)`);

    // ── Updated-at trigger ────────────────────────────────────
    await queryRunner.query(`
      CREATE OR REPLACE FUNCTION update_updated_at_column()
      RETURNS TRIGGER AS $$
      BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
      $$ language 'plpgsql';
    `);
    for (const table of ['users', 'workouts', 'workout_templates']) {
      await queryRunner.query(`
        CREATE TRIGGER "trg_${table}_updated_at"
        BEFORE UPDATE ON "${table}"
        FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
      `);
    }

    // ── Seed built-in exercise library ────────────────────────
    await queryRunner.query(`
      INSERT INTO "exercises" ("id","name","category","primary_muscle","secondary_muscles","equipment","exercise_type","instructions") VALUES
      ('00000000-0000-0000-0001-000000000001','Bench Press (Barbell)','Chest','Chest','{"Triceps","Front Deltoids"}','Barbell','weight_reps','Lie flat on bench. Lower bar to mid-chest, press up explosively. Keep feet flat and back slightly arched.'),
      ('00000000-0000-0000-0001-000000000002','Incline Dumbbell Press','Chest','Upper Chest','{"Front Deltoids","Triceps"}','Dumbbell','weight_reps','Set bench to 30-45 degrees. Press dumbbells from shoulder height to lockout, arcing them slightly inward.'),
      ('00000000-0000-0000-0001-000000000003','Cable Fly (Low to High)','Chest','Chest','{"Front Deltoids"}','Cable','weight_reps','Cables at ankle height. Bring handles together in sweeping arc to chest height. Maintain soft elbows.'),
      ('00000000-0000-0000-0001-000000000004','Dumbbell Pullover','Chest','Chest','{"Lats","Triceps"}','Dumbbell','weight_reps','Lie perpendicular on bench. Lower dumbbell behind head with slight elbow bend, pull over chest.'),
      ('00000000-0000-0000-0001-000000000005','Decline Barbell Press','Chest','Lower Chest','{"Triceps"}','Barbell','weight_reps','Feet secured on declined bench. Press bar from lower chest, keep elbows at 75 degrees.'),
      ('00000000-0000-0000-0002-000000000001','Deadlift (Conventional)','Back','Lower Back','{"Hamstrings","Glutes","Traps","Core"}','Barbell','weight_reps','Bar over mid-foot. Hip hinge, flat back, drive floor away. Keep bar close. Lock hips and knees at top.'),
      ('00000000-0000-0000-0002-000000000002','Barbell Row (Pendlay)','Back','Latissimus Dorsi','{"Rhomboids","Biceps","Rear Deltoids"}','Barbell','weight_reps','Bar on floor each rep. Parallel torso. Explosively row to lower chest. Lower controlled.'),
      ('00000000-0000-0000-0002-000000000003','Pull-Up (Overhand)','Back','Latissimus Dorsi','{"Biceps","Rear Deltoids","Core"}','Bodyweight','bodyweight_reps','Full hang. Pull until chin clears bar or chest touches. Full extension at bottom.'),
      ('00000000-0000-0000-0002-000000000004','Seated Cable Row','Back','Latissimus Dorsi','{"Rhomboids","Biceps"}','Cable','weight_reps','Sit tall, slight lean forward. Pull handle to abdomen, squeeze shoulder blades, control return.'),
      ('00000000-0000-0000-0002-000000000005','Single-Arm Dumbbell Row','Back','Latissimus Dorsi','{"Rhomboids","Biceps"}','Dumbbell','weight_reps','Brace on bench. Pull dumbbell to hip, elbow skims torso. Full shoulder depression at bottom.'),
      ('00000000-0000-0000-0003-000000000001','Squat (Barbell High Bar)','Legs','Quadriceps','{"Glutes","Hamstrings","Core"}','Barbell','weight_reps','Bar on upper traps. Break hips and knees together. Knees track toes. Depth at or below parallel.'),
      ('00000000-0000-0000-0003-000000000002','Romanian Deadlift','Legs','Hamstrings','{"Glutes","Lower Back"}','Barbell','weight_reps','Soft knees, hinge at hips. Lower bar along legs until hamstring stretch. Drive hips to stand.'),
      ('00000000-0000-0000-0003-000000000003','Leg Press (Machine)','Legs','Quadriceps','{"Glutes","Hamstrings"}','Machine','weight_reps','Feet shoulder-width. Lower until 90 degrees, press through heels. Do not lock knees at top.'),
      ('00000000-0000-0000-0003-000000000004','Bulgarian Split Squat','Legs','Quadriceps','{"Glutes","Hamstrings"}','Dumbbell','weight_reps','Rear foot elevated. Lower until front thigh is parallel. Drive through front heel to stand.'),
      ('00000000-0000-0000-0003-000000000005','Leg Curl (Machine)','Legs','Hamstrings','{"Calves"}','Machine','weight_reps','Face down. Curl heels to glutes. Slow eccentric. Avoid hip rotation.'),
      ('00000000-0000-0000-0003-000000000006','Calf Raise (Standing)','Legs','Calves','{}','Machine','weight_reps','Full range of motion. Pause at bottom stretch. Rise to tiptoe and squeeze.'),
      ('00000000-0000-0000-0004-000000000001','Overhead Press (Barbell)','Shoulders','Front Deltoids','{"Lateral Deltoids","Triceps","Upper Traps"}','Barbell','weight_reps','Grip just outside shoulders. Press bar overhead, lock out, lower under control to clavicle.'),
      ('00000000-0000-0000-0004-000000000002','Lateral Raise (Dumbbell)','Shoulders','Lateral Deltoids','{}','Dumbbell','weight_reps','Slight forward lean. Raise to ear height with soft elbows. Slow 3-4 second negative.'),
      ('00000000-0000-0000-0004-000000000003','Face Pull (Cable)','Shoulders','Rear Deltoids','{"External Rotators","Traps"}','Cable','weight_reps','Cable at eye level. Pull to face with elbows flared. Externally rotate at end of movement.'),
      ('00000000-0000-0000-0005-000000000001','Barbell Curl','Arms','Biceps','{"Brachialis"}','Barbell','weight_reps','Underhand grip. Elbows pinned at sides. Full curl to shoulder, squeeze, slow 2-count negative.'),
      ('00000000-0000-0000-0005-000000000002','Hammer Curl (Dumbbell)','Arms','Brachialis','{"Biceps","Brachioradialis"}','Dumbbell','weight_reps','Neutral grip. Curl with thumbs pointing up. Keeps wrists neutral throughout.'),
      ('00000000-0000-0000-0005-000000000003','Tricep Pushdown (Cable)','Arms','Triceps','{}','Cable','weight_reps','Elbows at sides. Extend to full lockout, squeeze triceps. Control return to 90 degrees.'),
      ('00000000-0000-0000-0005-000000000004','Close-Grip Bench Press','Arms','Triceps','{"Chest","Front Deltoids"}','Barbell','weight_reps','Grip 16 inches apart. Lower to lower chest. Keep elbows at 45-60 degrees. Press to lockout.'),
      ('00000000-0000-0000-0006-000000000001','Plank (Forearm)','Core','Core','{"Shoulders","Glutes"}','Bodyweight','duration','Forearms and toes. Straight line from head to heels. Squeeze glutes and core. Breathe normally.'),
      ('00000000-0000-0000-0006-000000000002','Cable Crunch','Core','Abs','{}','Cable','weight_reps','Kneel below cable. Hold rope behind neck. Flex spine, driving elbows to thighs. Slow return.'),
      ('00000000-0000-0000-0006-000000000003','Hanging Leg Raise','Core','Abs','{"Hip Flexors"}','Bodyweight','bodyweight_reps','Hang from bar. Raise straight legs to parallel or above. Avoid swinging. Lower controlled.'),
      ('00000000-0000-0000-0007-000000000001','Treadmill Run','Cardio','Cardiovascular','{"Quadriceps","Calves"}','Machine','cardio','Maintain consistent pace. Track heart rate. Interval option: alternate sprint and recovery periods.'),
      ('00000000-0000-0000-0007-000000000002','Rowing Machine','Cardio','Cardiovascular','{"Back","Arms","Core"}','Machine','cardio','Drive with legs first, then lean back, then arms. Ratio: 70% legs / 10% back / 20% arms.'),
      ('00000000-0000-0000-0007-000000000003','Assault Bike','Cardio','Cardiovascular','{}','Machine','cardio','Full body. Maintain cadence. Great for HIIT: 20s all-out / 40s recovery intervals.')
      ON CONFLICT ("id") DO NOTHING
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    const tables = [
      'body_measurements', 'user_streaks', 'personal_records', 'sets',
      'workout_exercises', 'workouts', 'workout_templates', 'exercises',
      'refresh_tokens', 'users',
    ];
    for (const table of tables) {
      await queryRunner.query(`DROP TABLE IF EXISTS "${table}" CASCADE`);
    }
    await queryRunner.query(`DROP FUNCTION IF EXISTS update_updated_at_column CASCADE`);
  }
}
