# Phase 5 — Live Scoring + Offline Queue

**Started:** 2026-04-09
**Status:** IN PROGRESS

## Goal
Score admin can enter live scores with offline support. Match flows from upcoming → live → completed. Points table auto-updates.

## Agent Breakdown (one at a time, review between each)

### Agent 1 — Offline Queue Infrastructure
- [ ] Hive setup (init in main.dart, type adapters)
- [ ] QueuedScoreEntry model with Hive type adapter
- [ ] OfflineQueueService (enqueue, flush, markSynced, getPending)
- [ ] ConnectivityProvider (stream of online/offline)
- [ ] Auto-flush on reconnect
- [ ] Queue status indicator widget

### Agent 2 — Score Entry Screen
- [ ] ScoreEntryScreen (full page, accessed from match detail)
- [ ] Cricket scoring: runs, wickets, overs, live note (e.g., "Need 43 in 28 balls")
- [ ] Volleyball scoring: sets won, current set score
- [ ] Badminton scoring: games won, current game score
- [ ] Sport-specific input fields based on sport.score_schema
- [ ] Save button → enqueue to Hive → flush if online
- [ ] Show queue status (pending/synced)
- [ ] "Complete Match" button with winner selection

### Agent 3 — Match Detail + Score Admin + Complete Flow
- [ ] Match detail screen (live score view for spectators)
- [ ] Score admin check (only tournament creator/admins can score)
- [ ] "Enter Score" button (visible only to admins)
- [ ] Complete match flow: select winner → result description → POST to Vercel
- [ ] Trigger 2 fires → points_table updates
- [ ] Match status badge updates (upcoming → live → completed)
- [ ] Dashboard "Created by you" shows matches with scores

## Vercel APIs (already exist)
- POST /api/scores/save — upsert match_scores
- POST /api/matches/complete — complete match + trigger standings

## DB Tables Used
- match_scores (innings_or_set, team_a_score, team_b_score, live_note, result)
- matches (status: upcoming/live/completed, winner_team_id)
- points_table (auto-calculated by Trigger 2)
