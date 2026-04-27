# Phase 4 — Tournament & Team Management — COMPLETED

**Started:** 2026-04-08
**Completed:** 2026-04-09

## What Was Built

### Vercel API (5 files modified/created)
- `api/tournaments/create.ts` — accepts full metadata (venue, city, category, sport settings)
- `api/teams/create.ts` — fixed captain_user_id, metadata default {}
- `api/teams/add-player.ts` — added name field, duplicate check (same team + same tournament)
- `api/players/search.ts` — NEW: search users by phone (GET endpoint)
- `api/fixtures/generate.ts` — added manual mode, fixed field names

### Flutter (12 files modified/created)
- `create_panel.dart` — full 3-step form (all fields from UI prototype, all 3 sports)
- `tournament_providers.dart` — real GraphQL queries (replaced all mock data)
- `tournament_detail_screen.dart` — 3 tabs (Matches/Teams/Standings)
- `tournament_list_screen.dart` — real data, async states, pull-to-refresh
- `tournament_card.dart` — real data fields
- `add_team_panel.dart` — NEW: team creation with logo picker
- `add_player_panel.dart` — NEW: phone search + error banner for duplicates
- `fixture_generator_panel.dart` — NEW: auto + manual fixture generation
- `graphql_service.dart` — NEW: direct Hasura query helper with JWT auto-refresh
- `vercel_api_service.dart` — added 401 auto-refresh
- `dashboard_providers.dart` — real GraphQL queries
- `dashboard_screen.dart` — async data states

### Hasura Permissions
- Enabled `allow_aggregations` on teams, matches, tournaments, players
- Added unique index `idx_players_unique_team_user` (prevent duplicate players per team)

## Bugs Fixed During Phase
- snake_case → camelCase field name mismatches (Flutter ↔ Vercel)
- JWT signature mismatch (Vercel env var reset)
- Auth gate not redirecting after sign-in (ref.watch → ref.listen + Navigator)
- JWT auto-refresh on 401 for both Vercel API and GraphQL
- Firebase session persistence after clear app data
- Aggregate permissions for user role
- captain_id → captain_user_id
- metadata null → {} default
- INSERT_PLAYER missing name field
- Duplicate player error shown inside panel (not behind it)

## What Works
- Create tournament (all 3 sports, all fields)
- Tournament list (real data, filters, pull-to-refresh)
- Tournament detail (info strip, 3 tabs)
- Add team with captain
- Add player with phone search
- Duplicate player prevention with clear error messages
- Generate fixtures (auto league/knockout)
- Manual match creation
- JWT auto-refresh (invisible to user)
- Proper auth flow (login, logout, auto-login, clear data)
