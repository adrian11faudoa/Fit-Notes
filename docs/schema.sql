-- ============================================================
-- FitForge Database Schema
-- Local: SQLite (via drift) | Cloud: PostgreSQL 15
-- ============================================================

-- USERS
CREATE TABLE users (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email         VARCHAR(255) UNIQUE,
  display_name  VARCHAR(100),
  avatar_url    TEXT,
  auth_provider VARCHAR(20) NOT NULL DEFAULT 'email', -- email | google | apple
  provider_id   TEXT,
  password_hash TEXT,
  is_premium    BOOLEAN NOT NULL DEFAULT FALSE,
  subscription_tier VARCHAR(20) DEFAULT 'free', -- free | pro_monthly | pro_yearly | lifetime
  subscription_expires_at TIMESTAMPTZ,
  revenuecat_user_id TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at    TIMESTAMPTZ
);

CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_provider ON users(auth_provider, provider_id);

-- BODY MEASUREMENTS
CREATE TABLE body_measurements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  weight_kg   DECIMAL(5,2),
  body_fat_pct DECIMAL(4,1),
  chest_cm    DECIMAL(5,1),
  waist_cm    DECIMAL(5,1),
  hips_cm     DECIMAL(5,1),
  bicep_cm    DECIMAL(5,1),
  thigh_cm    DECIMAL(5,1),
  notes       TEXT,
  measured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_measurements_user ON body_measurements(user_id, measured_at DESC);

-- EXERCISES (master library — shared + user-created)
CREATE TABLE exercises (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID REFERENCES users(id) ON DELETE CASCADE, -- NULL = built-in
  name            VARCHAR(150) NOT NULL,
  category        VARCHAR(50) NOT NULL, -- Chest | Back | Legs | Shoulders | Arms | Core | Cardio | ...
  primary_muscle  VARCHAR(50) NOT NULL,
  secondary_muscles TEXT[], -- array of muscle names
  equipment       VARCHAR(50), -- Barbell | Dumbbell | Machine | Bodyweight | Cable | ...
  exercise_type   VARCHAR(30) NOT NULL DEFAULT 'weight_reps', -- weight_reps | bodyweight_reps | duration | distance | cardio
  instructions    TEXT,
  image_url       TEXT,
  video_url       TEXT,
  is_custom       BOOLEAN NOT NULL DEFAULT FALSE,
  is_archived     BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_exercises_category ON exercises(category);
CREATE INDEX idx_exercises_muscle ON exercises(primary_muscle);
CREATE INDEX idx_exercises_user ON exercises(user_id) WHERE user_id IS NOT NULL;

-- WORKOUT TEMPLATES
CREATE TABLE workout_templates (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name        VARCHAR(100) NOT NULL,
  description TEXT,
  is_archived BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order  INTEGER NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- TEMPLATE EXERCISES (ordered list within a template)
CREATE TABLE template_exercises (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  template_id   UUID NOT NULL REFERENCES workout_templates(id) ON DELETE CASCADE,
  exercise_id   UUID NOT NULL REFERENCES exercises(id),
  sort_order    INTEGER NOT NULL DEFAULT 0,
  default_sets  INTEGER DEFAULT 3,
  default_reps  INTEGER,
  default_weight_kg DECIMAL(6,2),
  rest_seconds  INTEGER DEFAULT 90,
  notes         TEXT
);

-- WORKOUT SESSIONS
CREATE TABLE workouts (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  template_id   UUID REFERENCES workout_templates(id),
  name          VARCHAR(100) NOT NULL,
  notes         TEXT,
  started_at    TIMESTAMPTZ NOT NULL,
  finished_at   TIMESTAMPTZ,
  duration_secs INTEGER GENERATED ALWAYS AS (
    EXTRACT(EPOCH FROM (finished_at - started_at))::INTEGER
  ) STORED,
  total_volume_kg DECIMAL(10,2) DEFAULT 0,
  is_completed  BOOLEAN NOT NULL DEFAULT FALSE,
  is_synced     BOOLEAN NOT NULL DEFAULT FALSE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_workouts_user ON workouts(user_id, started_at DESC);
CREATE INDEX idx_workouts_unsynced ON workouts(user_id) WHERE is_synced = FALSE;

-- WORKOUT EXERCISES (exercises performed in a session)
CREATE TABLE workout_exercises (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workout_id    UUID NOT NULL REFERENCES workouts(id) ON DELETE CASCADE,
  exercise_id   UUID NOT NULL REFERENCES exercises(id),
  sort_order    INTEGER NOT NULL DEFAULT 0,
  notes         TEXT,
  superset_group INTEGER -- NULL = standalone, integer = superset group ID
);

CREATE INDEX idx_we_workout ON workout_exercises(workout_id);

-- SETS (the core logging unit)
CREATE TABLE sets (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workout_exercise_id UUID NOT NULL REFERENCES workout_exercises(id) ON DELETE CASCADE,
  set_number      INTEGER NOT NULL,
  set_type        VARCHAR(20) NOT NULL DEFAULT 'normal', -- warmup | normal | drop | failure
  weight_kg       DECIMAL(6,2),
  reps            INTEGER,
  duration_secs   INTEGER,    -- for timed sets
  distance_km     DECIMAL(7,3), -- for cardio
  rpe             DECIMAL(3,1), -- 6.0 - 10.0
  is_completed    BOOLEAN NOT NULL DEFAULT FALSE,
  is_pr           BOOLEAN NOT NULL DEFAULT FALSE,
  notes           TEXT,
  logged_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_sets_workout_exercise ON sets(workout_exercise_id);

-- PERSONAL RECORDS
CREATE TABLE personal_records (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  exercise_id   UUID NOT NULL REFERENCES exercises(id),
  record_type   VARCHAR(20) NOT NULL, -- max_weight | max_reps | max_volume | max_1rm
  value         DECIMAL(10,2) NOT NULL,
  set_id        UUID REFERENCES sets(id),
  workout_id    UUID REFERENCES workouts(id),
  achieved_at   TIMESTAMPTZ NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, exercise_id, record_type)
);

CREATE INDEX idx_prs_user_exercise ON personal_records(user_id, exercise_id);

-- STREAKS
CREATE TABLE user_streaks (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  current_streak  INTEGER NOT NULL DEFAULT 0,
  longest_streak  INTEGER NOT NULL DEFAULT 0,
  last_workout_date DATE,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- CLOUD SYNC LOG (for conflict resolution)
CREATE TABLE sync_log (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  entity_type VARCHAR(50) NOT NULL, -- workout | set | exercise | measurement
  entity_id   UUID NOT NULL,
  operation   VARCHAR(10) NOT NULL, -- create | update | delete
  payload     JSONB NOT NULL,
  device_id   TEXT,
  synced_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_sync_user_time ON sync_log(user_id, synced_at DESC);

-- ============================================================
-- HELPER FUNCTIONS
-- ============================================================

-- Epley 1RM Estimate: weight × (1 + reps/30)
CREATE OR REPLACE FUNCTION estimated_1rm(weight_kg DECIMAL, reps INTEGER)
RETURNS DECIMAL AS $$
  SELECT ROUND((weight_kg * (1.0 + reps::DECIMAL / 30.0))::DECIMAL, 2);
$$ LANGUAGE SQL IMMUTABLE;

-- Auto-update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_users_updated_at BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_workouts_updated_at BEFORE UPDATE ON workouts
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_templates_updated_at BEFORE UPDATE ON workout_templates
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ============================================================
-- SEED DATA — Built-in Exercise Library (sample)
-- ============================================================

INSERT INTO exercises (id, name, category, primary_muscle, secondary_muscles, equipment, exercise_type, instructions) VALUES
-- CHEST
('00000000-0000-0000-0000-000000000001', 'Bench Press (Barbell)', 'Chest', 'Chest', ARRAY['Triceps','Front Deltoids'], 'Barbell', 'weight_reps', 'Lie flat on bench, grip bar slightly wider than shoulder width, lower to chest, press up explosively.'),
('00000000-0000-0000-0000-000000000002', 'Incline Dumbbell Press', 'Chest', 'Upper Chest', ARRAY['Front Deltoids','Triceps'], 'Dumbbell', 'weight_reps', 'Set bench to 30-45°. Press dumbbells up from shoulder level, squeeze at top.'),
('00000000-0000-0000-0000-000000000003', 'Cable Fly', 'Chest', 'Chest', ARRAY['Front Deltoids'], 'Cable', 'weight_reps', 'Stand between cables set high. Bring handles together in hugging motion, maintain slight elbow bend.'),
-- BACK
('00000000-0000-0000-0000-000000000010', 'Deadlift (Conventional)', 'Back', 'Lower Back', ARRAY['Hamstrings','Glutes','Traps'], 'Barbell', 'weight_reps', 'Hip-width stance, grip just outside legs. Brace core, drive floor away, keep bar close to body.'),
('00000000-0000-0000-0000-000000000011', 'Pull-Up', 'Back', 'Latissimus Dorsi', ARRAY['Biceps','Rear Deltoids'], 'Bodyweight', 'bodyweight_reps', 'Hang from bar with overhand grip. Pull elbows to sides, chin over bar. Full extension at bottom.'),
('00000000-0000-0000-0000-000000000012', 'Barbell Row', 'Back', 'Latissimus Dorsi', ARRAY['Rhomboids','Biceps','Lower Back'], 'Barbell', 'weight_reps', 'Hinge at hips, back parallel to floor. Row bar to lower chest, lead with elbows.'),
-- LEGS
('00000000-0000-0000-0000-000000000020', 'Squat (Barbell)', 'Legs', 'Quadriceps', ARRAY['Glutes','Hamstrings','Core'], 'Barbell', 'weight_reps', 'Bar on upper traps, feet shoulder-width. Break at hips and knees simultaneously, depth to parallel or below.'),
('00000000-0000-0000-0000-000000000021', 'Romanian Deadlift', 'Legs', 'Hamstrings', ARRAY['Glutes','Lower Back'], 'Barbell', 'weight_reps', 'Hip hinge with soft knees. Lower bar along legs until hamstring stretch, drive hips forward to stand.'),
('00000000-0000-0000-0000-000000000022', 'Leg Press', 'Legs', 'Quadriceps', ARRAY['Glutes','Hamstrings'], 'Machine', 'weight_reps', 'Feet shoulder-width on platform. Lower weight until 90° knee angle, press through heels.'),
-- SHOULDERS
('00000000-0000-0000-0000-000000000030', 'Overhead Press (Barbell)', 'Shoulders', 'Front Deltoids', ARRAY['Triceps','Lateral Deltoids'], 'Barbell', 'weight_reps', 'Grip just outside shoulders, press bar overhead, lock out, lower under control.'),
('00000000-0000-0000-0000-000000000031', 'Lateral Raise (Dumbbell)', 'Shoulders', 'Lateral Deltoids', ARRAY[], 'Dumbbell', 'weight_reps', 'Slight lean forward, raise dumbbells to ear height with soft elbows, slow negative.'),
-- ARMS
('00000000-0000-0000-0000-000000000040', 'Barbell Curl', 'Arms', 'Biceps', ARRAY['Brachialis'], 'Barbell', 'weight_reps', 'Underhand grip, elbows pinned to sides. Curl to shoulder, squeeze at top, slow negative.'),
('00000000-0000-0000-0000-000000000041', 'Tricep Pushdown (Cable)', 'Arms', 'Triceps', ARRAY[], 'Cable', 'weight_reps', 'Elbows at sides, push bar to full extension, squeeze triceps, controlled return.'),
-- CORE
('00000000-0000-0000-0000-000000000050', 'Plank', 'Core', 'Core', ARRAY['Shoulders'], 'Bodyweight', 'duration', 'Forearm plank, neutral spine, squeeze glutes. Hold position without sagging hips.'),
('00000000-0000-0000-0000-000000000051', 'Cable Crunch', 'Core', 'Abs', ARRAY[], 'Cable', 'weight_reps', 'Kneel facing cable. Hold rope behind neck, flex spine bringing elbows to thighs.'),
-- CARDIO
('00000000-0000-0000-0000-000000000060', 'Treadmill Run', 'Cardio', 'Cardiovascular', ARRAY['Legs'], 'Machine', 'cardio', 'Steady state or interval running. Track pace, distance, and heart rate.'),
('00000000-0000-0000-0000-000000000061', 'Rowing Machine', 'Cardio', 'Cardiovascular', ARRAY['Back','Arms'], 'Machine', 'cardio', 'Drive with legs first, then lean back, then pull handle to lower chest. Reverse for return.');
