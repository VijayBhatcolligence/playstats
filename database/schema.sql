-- ============================================
-- PlayStats V2 — Complete Database Schema
-- ============================================
-- Run this in Nhost Dashboard → Hasura Console → SQL tab.
-- This creates all tables, indexes, triggers, and seed data.
-- ============================================

-- Enable UUID generation
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================
-- 1. SPORTS (lookup table — seeded, never written by app)
-- ============================================
CREATE TABLE sports (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL UNIQUE,
  score_type    TEXT NOT NULL DEFAULT 'text' CHECK (score_type IN ('text', 'integer')),
  score_schema  JSONB NOT NULL DEFAULT '{}',
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 2. USERS (mirrors auth.users + extends with app fields)
-- ============================================
CREATE TABLE users (
  id             UUID PRIMARY KEY,
  name           TEXT,
  handle         TEXT UNIQUE,
  mobile_number  TEXT UNIQUE,
  avatar_url     TEXT,
  is_shadow      BOOLEAN NOT NULL DEFAULT false,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 3. TOURNAMENTS
-- ============================================
CREATE TABLE tournaments (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name         TEXT NOT NULL,
  sport_id     UUID NOT NULL REFERENCES sports(id),
  format       TEXT NOT NULL CHECK (format IN ('league', 'knockout', 'league_knockout', 'group_knockout')),
  is_public    BOOLEAN NOT NULL DEFAULT true,
  status       TEXT NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'ongoing', 'completed')),
  start_date   DATE,
  end_date     DATE,
  created_by   UUID NOT NULL REFERENCES users(id),
  metadata     JSONB NOT NULL DEFAULT '{}',
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 4. TOURNAMENT ADMINS (organizers with score-entry access)
-- ============================================
CREATE TABLE tournament_admins (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  user_id         UUID REFERENCES users(id),
  phone           TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(tournament_id, user_id)
);

-- ============================================
-- 5. TEAMS (tournament-scoped)
-- ============================================
CREATE TABLE teams (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  captain_user_id UUID REFERENCES users(id),
  metadata        JSONB NOT NULL DEFAULT '{}',  -- logo_url, jersey_color, etc.
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 6. PLAYERS
-- ============================================
CREATE TABLE players (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  team_id        UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
  user_id        UUID REFERENCES users(id),
  name           TEXT NOT NULL,
  jersey_number  SMALLINT,
  metadata       JSONB NOT NULL DEFAULT '{}',
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 7. MATCHES
-- ============================================
CREATE TABLE matches (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  team_a_id       UUID NOT NULL REFERENCES teams(id),
  team_b_id       UUID NOT NULL REFERENCES teams(id),
  status          TEXT NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'live', 'completed')),
  winner_team_id  UUID REFERENCES teams(id),
  round           TEXT,           -- 'QF', 'SF', 'Final', 'League', 'Group A', etc.
  match_number    SMALLINT,
  scheduled_at    TIMESTAMPTZ,
  venue           TEXT,
  metadata        JSONB NOT NULL DEFAULT '{}',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- 8. MATCH SCORES (one row per innings/set)
-- ============================================
CREATE TABLE match_scores (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  match_id        UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  innings_or_set  SMALLINT NOT NULL DEFAULT 1,
  team_a_score    TEXT,
  team_b_score    TEXT,
  live_note       TEXT,           -- "Need 43 runs in 28 balls"
  result          TEXT,           -- "Team A won by 13 runs" (only on completion)
  is_current      BOOLEAN NOT NULL DEFAULT true,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(match_id, innings_or_set)
);

-- ============================================
-- 9. POINTS TABLE (materialized — written by Trigger 2 only)
-- ============================================
CREATE TABLE points_table (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  team_id         UUID NOT NULL REFERENCES teams(id),
  played          INT NOT NULL DEFAULT 0,
  won             INT NOT NULL DEFAULT 0,
  lost            INT NOT NULL DEFAULT 0,
  drawn           INT NOT NULL DEFAULT 0,
  points          INT NOT NULL DEFAULT 0,
  net_run_rate    DECIMAL(6,3),
  metadata        JSONB NOT NULL DEFAULT '{}',
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(tournament_id, team_id)
);

-- ============================================
-- 10. USER TOURNAMENT FOLLOWS
-- ============================================
CREATE TABLE user_tournament_follows (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, tournament_id)
);

-- ============================================
-- 11. DEVICES (FCM tokens)
-- ============================================
CREATE TABLE devices (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  fcm_token  TEXT NOT NULL,
  platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, fcm_token)
);

-- ============================================
-- 12. NOTIFICATIONS
-- ============================================
CREATE TABLE notifications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  tournament_id   UUID REFERENCES tournaments(id),
  title           TEXT NOT NULL,
  body            TEXT NOT NULL,
  is_read         BOOLEAN NOT NULL DEFAULT false,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================
-- INDEXES
-- ============================================
CREATE INDEX idx_tournaments_sport ON tournaments(sport_id);
CREATE INDEX idx_tournaments_created_by ON tournaments(created_by);
CREATE INDEX idx_teams_tournament ON teams(tournament_id);
CREATE INDEX idx_players_team ON players(team_id);
CREATE INDEX idx_players_user ON players(user_id);
CREATE INDEX idx_matches_tournament ON matches(tournament_id);
CREATE INDEX idx_matches_status ON matches(status);
CREATE INDEX idx_match_scores_match ON match_scores(match_id);
CREATE INDEX idx_points_table_tournament ON points_table(tournament_id);
CREATE INDEX idx_devices_user ON devices(user_id);
CREATE INDEX idx_notifications_user ON notifications(user_id, is_read);
CREATE INDEX idx_user_follows_user ON user_tournament_follows(user_id);
CREATE INDEX idx_tournament_admins_tournament ON tournament_admins(tournament_id);

-- ============================================
-- TRIGGER 1 — Shadow User Linkage
-- ============================================
-- Fires when a new row is inserted into public.users with is_shadow=false.
-- Links any tournament_admin records that were created with phone only.
CREATE OR REPLACE FUNCTION link_shadow_tournament_admin()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.is_shadow = false AND NEW.mobile_number IS NOT NULL THEN
    UPDATE tournament_admins
    SET user_id = NEW.id
    WHERE phone = NEW.mobile_number AND user_id IS NULL;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_link_shadow_admin
  AFTER INSERT ON users
  FOR EACH ROW
  EXECUTE FUNCTION link_shadow_tournament_admin();

-- ============================================
-- TRIGGER 2 — Standings Recalculation
-- ============================================
-- Fires when a match row is updated to status='completed'.
-- Recalculates points_table from scratch for the tournament.
CREATE OR REPLACE FUNCTION recalculate_standings()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
    -- Delete current standings for this tournament
    DELETE FROM points_table WHERE tournament_id = NEW.tournament_id;

    -- Recalculate from all completed matches
    INSERT INTO points_table (tournament_id, team_id, played, won, lost, points)
    SELECT
      NEW.tournament_id,
      t.id AS team_id,
      COUNT(m.id) AS played,
      COUNT(CASE WHEN m.winner_team_id = t.id THEN 1 END) AS won,
      COUNT(CASE WHEN m.winner_team_id IS NOT NULL AND m.winner_team_id != t.id THEN 1 END) AS lost,
      COUNT(CASE WHEN m.winner_team_id = t.id THEN 1 END) * 2 AS points
    FROM teams t
    JOIN matches m ON (m.team_a_id = t.id OR m.team_b_id = t.id)
    WHERE m.tournament_id = NEW.tournament_id
      AND m.status = 'completed'
    GROUP BY t.id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_recalculate_standings
  AFTER UPDATE ON matches
  FOR EACH ROW
  EXECUTE FUNCTION recalculate_standings();

-- ============================================
-- SEED DATA — Sports
-- ============================================
INSERT INTO sports (name, score_type, score_schema) VALUES
  ('Cricket', 'text', '{"fields": ["runs", "wickets", "overs"], "live_note_template": "Need {runs} runs in {balls} balls"}'),
  ('Volleyball', 'integer', '{"fields": ["sets_won"], "max_sets": 5, "points_to_win_set": 25}'),
  ('Badminton', 'integer', '{"fields": ["sets_won"], "max_sets": 3, "points_to_win_set": 21}');
