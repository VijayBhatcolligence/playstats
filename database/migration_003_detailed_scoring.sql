-- ===============================================================
-- Migration 003: Detailed Scoring Tables
-- Ball-by-ball (cricket) + Point-by-point (volleyball/badminton)
-- ===============================================================
-- Run this in Nhost Dashboard -> Hasura Console -> SQL tab.
-- Depends on: schema.sql (tables: matches, teams, players, users)
-- ===============================================================

-- ===============================================================
-- 1. MATCH CONFIG
-- Stores per-match configuration: sport-specific settings,
-- toss info, umpire details, and post-match awards.
-- One row per match (UNIQUE on match_id).
-- ===============================================================
CREATE TABLE match_config (
  id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id                UUID NOT NULL UNIQUE REFERENCES matches(id) ON DELETE CASCADE,
  sport_type              TEXT NOT NULL CHECK (sport_type IN ('cricket', 'volleyball', 'badminton')),

  -- Cricket-specific settings
  overs_per_innings       SMALLINT,
  balls_per_over          SMALLINT DEFAULT 6,
  ball_type               TEXT,          -- 'leather', 'tennis', 'rubber', etc.
  pitch_type              TEXT,          -- 'turf', 'matting', 'cement', etc.

  -- Toss details
  toss_winner_team_id     UUID REFERENCES teams(id),
  toss_decision           TEXT CHECK (toss_decision IN ('bat', 'bowl', NULL)),

  -- Volleyball-specific settings
  sets_to_win             SMALLINT,      -- e.g. 3 (best of 5)
  points_per_set          SMALLINT DEFAULT 25,
  final_set_points        SMALLINT DEFAULT 15,

  -- Badminton-specific settings
  games_to_win            SMALLINT DEFAULT 2,
  points_per_game         SMALLINT DEFAULT 21,
  match_type              TEXT,          -- 'singles', 'doubles', 'mixed_doubles'
  shuttlecock_type        TEXT,          -- 'feather', 'synthetic'

  -- General match details
  court_type              TEXT,          -- 'indoor', 'outdoor', 'grass', etc.
  umpire_1_name           TEXT,
  umpire_1_phone          TEXT,
  umpire_2_name           TEXT,
  umpire_2_phone          TEXT,
  scorer_user_id          UUID REFERENCES users(id),

  -- Post-match awards
  man_of_match_player_id  UUID REFERENCES players(id),
  result_text             TEXT,          -- 'Team A won by 5 wickets'

  metadata                JSONB NOT NULL DEFAULT '{}',
  created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ===============================================================
-- 2. INNINGS (cricket)
-- One row per innings in a cricket match.
-- Tracks aggregate totals and extras breakdown.
-- ===============================================================
CREATE TABLE innings (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id            UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  innings_number      SMALLINT NOT NULL,       -- 1, 2, (3, 4 for test-style)
  batting_team_id     UUID NOT NULL REFERENCES teams(id),
  bowling_team_id     UUID NOT NULL REFERENCES teams(id),
  total_runs          INT NOT NULL DEFAULT 0,
  total_wickets       SMALLINT NOT NULL DEFAULT 0,
  total_overs         DECIMAL(5,1) NOT NULL DEFAULT 0.0,
  total_extras        INT NOT NULL DEFAULT 0,
  extras_wides        INT NOT NULL DEFAULT 0,
  extras_no_balls     INT NOT NULL DEFAULT 0,
  extras_byes         INT NOT NULL DEFAULT 0,
  extras_leg_byes     INT NOT NULL DEFAULT 0,
  target              INT,                     -- chase target (2nd innings)
  is_completed        BOOLEAN NOT NULL DEFAULT false,
  completed_reason    TEXT,                    -- 'all_out', 'overs_finished', 'declared', 'target_reached'
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(match_id, innings_number)
);

-- ===============================================================
-- 3. BALL EVENTS (cricket)
-- One row per ball delivered. Captures runs, extras, wickets,
-- and running match totals at that point in time.
-- ===============================================================
CREATE TABLE ball_events (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id            UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  innings_id          UUID NOT NULL REFERENCES innings(id) ON DELETE CASCADE,
  over_number         SMALLINT NOT NULL,       -- 0-indexed over
  ball_number         SMALLINT NOT NULL,       -- ball within the over (1-6)
  sequence_number     INT NOT NULL,            -- global sequence for undo/redo ordering

  -- Players involved
  batsman_id          UUID NOT NULL REFERENCES players(id),
  non_striker_id      UUID NOT NULL REFERENCES players(id),
  bowler_id           UUID NOT NULL REFERENCES players(id),

  -- Runs
  runs_scored         SMALLINT NOT NULL DEFAULT 0,
  is_boundary_four    BOOLEAN NOT NULL DEFAULT false,
  is_boundary_six     BOOLEAN NOT NULL DEFAULT false,

  -- Extras
  is_wide             BOOLEAN NOT NULL DEFAULT false,
  is_no_ball          BOOLEAN NOT NULL DEFAULT false,
  is_bye              BOOLEAN NOT NULL DEFAULT false,
  is_leg_bye          BOOLEAN NOT NULL DEFAULT false,
  extra_runs          SMALLINT NOT NULL DEFAULT 0,

  -- Wicket
  is_wicket           BOOLEAN NOT NULL DEFAULT false,
  wicket_type         TEXT,                    -- 'bowled', 'caught', 'lbw', 'run_out', 'stumped', etc.
  dismissed_player_id UUID REFERENCES players(id),
  fielder_id          UUID REFERENCES players(id),

  -- Running totals (snapshot at this ball)
  total_score         INT NOT NULL DEFAULT 0,
  total_wickets       SMALLINT NOT NULL DEFAULT 0,
  total_overs_display TEXT,                    -- e.g. '4.3'

  is_legal_ball       BOOLEAN NOT NULL DEFAULT true,
  timestamp           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metadata            JSONB NOT NULL DEFAULT '{}'
);

CREATE INDEX idx_ball_events_innings ON ball_events(innings_id, sequence_number);
CREATE INDEX idx_ball_events_match ON ball_events(match_id);
CREATE INDEX idx_ball_events_batsman ON ball_events(batsman_id);
CREATE INDEX idx_ball_events_bowler ON ball_events(bowler_id);

-- ===============================================================
-- 4. POINT EVENTS (volleyball + badminton)
-- One row per point scored. Tracks set/game number, per-point
-- scores, and serving info.
-- ===============================================================
CREATE TABLE point_events (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id            UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  set_or_game_number  SMALLINT NOT NULL,       -- set (volleyball) or game (badminton)
  point_number        INT NOT NULL,            -- sequential within set/game
  scoring_team_id     UUID NOT NULL REFERENCES teams(id),

  -- Score after this point
  team_a_score        SMALLINT NOT NULL DEFAULT 0,
  team_b_score        SMALLINT NOT NULL DEFAULT 0,

  -- Flags
  is_set_point        BOOLEAN NOT NULL DEFAULT false,   -- was this set/game point?
  is_match_point      BOOLEAN NOT NULL DEFAULT false,   -- was this match point?

  -- Serving info (volleyball rotation, badminton serve)
  serving_team_id     UUID REFERENCES teams(id),
  point_type          TEXT,                    -- 'ace', 'kill', 'block', 'error', 'smash', etc.
  timestamp           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  metadata            JSONB NOT NULL DEFAULT '{}'
);

CREATE INDEX idx_point_events_match ON point_events(match_id, set_or_game_number, point_number);

-- ===============================================================
-- 5. MATCH PLAYERS (playing XI / lineup)
-- Records which players are in the match lineup, with batting
-- order and roles (captain, keeper).
-- ===============================================================
CREATE TABLE match_players (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id            UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  team_id             UUID NOT NULL REFERENCES teams(id),
  player_id           UUID NOT NULL REFERENCES players(id),
  batting_order       SMALLINT,                -- 1-11 for cricket, NULL for others
  is_keeper           BOOLEAN NOT NULL DEFAULT false,
  is_captain          BOOLEAN NOT NULL DEFAULT false,
  role                TEXT,                    -- 'batsman', 'bowler', 'all_rounder', 'spiker', 'setter', 'libero', etc.
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(match_id, player_id)
);

CREATE INDEX idx_match_players_match ON match_players(match_id, team_id);

-- ===============================================================
-- 6. SET RESULTS (volleyball + badminton)
-- One row per completed set/game. Stores final scores and winner.
-- ===============================================================
CREATE TABLE set_results (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id            UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  set_or_game_number  SMALLINT NOT NULL,       -- which set/game (1, 2, 3, ...)
  team_a_final_score  SMALLINT NOT NULL,
  team_b_final_score  SMALLINT NOT NULL,
  winner_team_id      UUID NOT NULL REFERENCES teams(id),
  duration_minutes    SMALLINT,                -- optional duration of this set
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(match_id, set_or_game_number)
);
