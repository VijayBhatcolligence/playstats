-- Migration 002: Prevent duplicate players in same team
-- Same user_id cannot appear twice in the same team
-- But same user CAN be in different teams (different tournaments)
-- Players without user_id (name-only) are not constrained

CREATE UNIQUE INDEX IF NOT EXISTS idx_players_unique_team_user
  ON players(team_id, user_id)
  WHERE user_id IS NOT NULL;
