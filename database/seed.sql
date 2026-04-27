-- ============================================
-- PlayStats V2 — Seed Data
-- ============================================
-- Run this ONLY if you ran schema.sql without the seed section,
-- or if you need to re-seed the sports table.
-- ============================================

INSERT INTO sports (name, score_type, score_schema) VALUES
  ('Cricket', 'text', '{"fields": ["runs", "wickets", "overs"], "live_note_template": "Need {runs} runs in {balls} balls"}'),
  ('Volleyball', 'integer', '{"fields": ["sets_won"], "max_sets": 5, "points_to_win_set": 25}'),
  ('Badminton', 'integer', '{"fields": ["sets_won"], "max_sets": 3, "points_to_win_set": 21}')
ON CONFLICT (name) DO NOTHING;
