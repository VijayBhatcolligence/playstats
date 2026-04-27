# Phase 5B — Professional Ball-by-Ball / Point-by-Point Scoring

**Started:** 2026-04-09
**Status:** IN PROGRESS

---

## 10 Agents — Sequential, Review Between Each

### Agent 1 — DB Migration + Match Config API
**Status:** DONE
- 6 tables created in Hasura
- All tracked with relationships + permissions (user + public SELECT)
- Vercel: POST /api/scoring (action: config | players) — merged into single endpoint (12 function limit)
- Deployed to production
- 6 new tables: match_config, innings, ball_events, point_events, match_players, set_results
- Vercel: POST /api/scoring/config, POST /api/scoring/players
- Migration SQL file for Hasura

### Agent 2 — Cricket Ball Event API (Vercel)
**Status:** DONE
- action: "ball" — record delivery with full over/ball/sequence calculation
- action: "undo-ball" — delete last ball, recalculate totals
- action: "innings" — create/complete innings, auto-detect match winner
- All in scoring.ts (946 lines), 12 functions still at limit
- Deployed to production
- POST /api/scoring/ball (record delivery)
- POST /api/scoring/undo-ball (undo last ball)
- POST /api/scoring/innings (create/complete innings)
- Auto-calculates over/ball numbers, running totals
- Updates match_scores for backward compat

### Agent 3 — Point Event API (Vercel) — Volleyball + Badminton
**Status:** DONE
- action: "point" — record point with auto set/game/match win detection
- action: "undo-point" — delete last point, reopen set/match if needed
- Volleyball: >=25 + 2 lead (deuce), final set >=15 + 2 lead
- Badminton: >=21 + 2 lead, hard cap at 30
- Backward compat: updates match_scores + result text
- scoring.ts now 1375 lines, all 7 actions working
- Deployed to production
- POST /api/scoring/point (record point)
- POST /api/scoring/undo-point
- Auto-detects set/game win (deuce rules, 30-cap for badminton)
- Auto-completes match when sets_to_win reached

### Agent 4 — Flutter Models + Queue Expansion
**Status:** DONE
- 6 data models: MatchConfig, InningsModel, BallEvent, PointEvent, MatchPlayer, SetResult
- QueuedEventEntry Hive model (typeId=1) with manual adapter
- OfflineQueueService expanded: event queue (max 500), flush to /api/scoring
- QueueNotifier: saveEvent() + flushEvents() + flushAll()
- main.dart: registers adapter + opens event_queue box
- QueueStatusBadge: shows total pending (scores + events)
- Dart models for all 6 new tables
- QueuedEventEntry Hive model (typeId=1) for ball/point events
- Expand offline_queue_service for event queue (max 500)
- Register new adapter in main.dart

### Agent 5 — Flutter Cricket Pre-Match Setup UI
**Status:** DONE
- 4-step wizard: Config → Toss → Playing XI → Umpires+Start
- Animated coin toss (Y-axis rotation, random result)
- Playing XI selector with C/WK badges
- Ball type + pitch type selection cards
- Posts to /api/scoring (config + players)
- Multi-step wizard: config → toss → playing XI → umpires
- Animated coin toss UI
- Playing XI selector (checkboxes, captain/keeper marks)
- POST to /api/scoring/config + /api/scoring/players

### Agent 6 — Flutter Cricket Ball-by-Ball Scoring Screen — DONE
**Status:** PENDING
- Run buttons: 0, 1, 2, 3, 4, 6
- Extras: Wide, No-ball, Bye, Leg-bye
- Wicket panel: type selection + dismissed batsman
- Over summary dots (., 1, 4, 6, W, Wd)
- Bowler selector (new over), batsman selector (after wicket)
- Mini scorecard (current batsmen + bowler stats)
- Strike rotation logic
- LiveScoringNotifier (Riverpod StateNotifier)

### Agent 7 — Flutter Cricket Scorecard + Innings Break + Result
**Status:** PENDING
- Full scorecard: batting card, bowling card, extras, fall of wickets
- Innings break dialog with summary
- 2nd innings target display + required run rate
- Auto-result: "Won by X wickets" / "Won by X runs" / "Tied"
- Man of the Match selection

### Agent 8 — Flutter Volleyball Scoring Screen
**Status:** DONE
- Setup screen: best of 3/5, points per set, court type
- Scoring screen: two big point buttons, set win detection (deuce rules)
- Scoreboard, set history bar
- VolleyballScoringNotifier with optimistic updates + offline queue
- Two big "Team A Point" / "Team B Point" buttons
- Live set score display
- Set history bar
- Auto set win: >=25, lead >=2 (deuce at 24-24)
- Final set: >=15, lead >=2
- Match win: sets_to_win reached
- Pre-match setup: best of 3/5, points per set

### Agent 9 — Flutter Badminton Scoring Screen
**Status:** DONE
- Setup screen: singles/doubles/mixed, points per game, shuttlecock type
- Scoring screen: point buttons + service tracking
- Badminton scoreboard with service indicator + interval at 11
- Game win: >=21 + 2 lead, hard cap 30
- BadmintonScoringNotifier with offline queue
- Point-by-point with service tracking
- Game win: >=21, lead >=2, max 30
- Service indicator (who serves)
- Interval at 11 points
- Pre-match setup: singles/doubles, shuttle type

### Agent 10 — Router + Integration + Read Queries
**Status:** DONE
- ScoreEntryScreen → smart router (check config → route to right sport)
- MatchDetailScreen → enhanced score display + View Scorecard button
- Live scoring read providers for spectator view
- BasicScoreEntryScreen preserved as legacy fallback
- All constructor params verified across full navigation chain
- 84 Dart files total, zero errors
- ScoreEntryScreen becomes router (basic vs detailed)
- GraphQL read queries for ball_events, point_events
- Match detail screen shows ball-by-ball data
- Live ball feed widget for spectators
- Backward compat: legacy matches use basic scoring

---

## New Database Tables

### match_config
- match_id (FK, unique), sport_type
- Cricket: overs_per_innings, balls_per_over, ball_type, pitch_type
- Toss: toss_winner_team_id, toss_decision (bat/bowl)
- Volleyball: sets_to_win, points_per_set, final_set_points
- Badminton: games_to_win, points_per_game, match_type, shuttlecock_type
- Umpires: umpire_1_name, umpire_1_phone, umpire_2_name, umpire_2_phone
- Post-match: man_of_match_player_id, result_text

### innings (cricket only)
- match_id, innings_number (1/2), batting_team_id, bowling_team_id
- total_runs, total_wickets, total_overs, total_extras
- extras breakdown: wides, no_balls, byes, leg_byes
- target (2nd innings), is_completed, completed_reason

### ball_events (cricket only)
- innings_id, over_number, ball_number, sequence_number
- batsman_id, non_striker_id, bowler_id
- runs_scored, is_boundary_four, is_boundary_six
- Extras: is_wide, is_no_ball, is_bye, is_leg_bye, extra_runs
- Wicket: is_wicket, wicket_type, dismissed_player_id, fielder_id
- Running totals: total_score, total_wickets, total_overs_display

### point_events (volleyball + badminton)
- match_id, set_or_game_number, point_number
- scoring_team_id, serving_team_id
- Running: team_a_score, team_b_score
- Flags: is_set_point, is_match_point
- point_type (ace, kill, block, error, etc.)

### match_players
- match_id, team_id, player_id
- batting_order, is_keeper, is_captain, role

### set_results (volleyball + badminton)
- match_id, set_or_game_number
- team_a_final_score, team_b_final_score, winner_team_id

---

## Key Design Decisions
1. Offline first — all events queue to Hive, flush when online
2. Backward compatible — match_scores updated as side effect
3. Optimistic UI — local state instant, server sync background
4. Sequential flush — events must arrive in order
5. Idempotent — UUID per event, ON CONFLICT DO NOTHING
6. Event queue max 500 (vs 50 for basic scores)

---

## Files Created Per Agent
(Updated as agents complete)
