# Phase 4 — Tournament & Team Management (Organizer Flows)

**Started:** 2026-04-08
**Status:** COMPLETED
**Completed:** 2026-04-08

## Goal
Organizer can create tournaments (all 3 sports), add teams with logos, add players (with phone search), and generate fixtures (auto or manual). All data persists in Nhost.

## Tasks

### 1. Vercel API Updates
- [ ] Update `/api/tournaments/create` — accept full metadata (category, venue, city, organizer, sport settings, min/max teams/players)
- [ ] Add `/api/players/search` — search app_users by phone (for add-player autocomplete)
- [ ] Update `/api/teams/create` — accept logo URL in metadata
- [ ] Update `/api/fixtures/generate` — support manual match creation mode

### 2. Flutter — Create Tournament (3-step form, ALL fields)
- [ ] Step 1: Quick Match or Tournament selection
- [ ] Step 2 (Tournament): Name, dates, venue/city, organizer, category, team limits, rules upload
- [ ] Step 2 (Quick Match): Team A, Team B, date, time, venue, city
- [ ] Step 3: Sport-specific settings (cricket/volleyball/badminton — ALL fields from prototype)
- [ ] Calls Vercel API on submit → saves to Nhost

### 3. Flutter — Tournament List (real data)
- [ ] Replace mock data with GraphQL queries to Nhost
- [ ] Filter by sport + status (mine/all/active/upcoming/finished)
- [ ] Show real team count, match progress, venue

### 4. Flutter — Tournament Detail Screen
- [ ] Info strip (format, teams, progress bar)
- [ ] Matches tab (fixture list with status filters: all/upcoming/live/completed)
- [ ] Teams tab (team cards with logo, captain, player count)
- [ ] Standings tab (basic points table: P/W/L/Pts)
- [ ] Dropdown menu: Share link, Score Admins, Regenerate, Delete

### 5. Flutter — Add Team (slide panel)
- [ ] Team name, captain name, captain phone
- [ ] Logo upload (image picker → Nhost Storage)
- [ ] Calls Vercel `/api/teams/create`

### 6. Flutter — Add Player (slide panel with phone search)
- [ ] Phone input with real-time search against app_users
- [ ] If user found → show name, tap to add
- [ ] If not found → manual name entry → shadow user created
- [ ] Jersey number (optional)
- [ ] Calls Vercel `/api/teams/add-player`

### 7. Flutter — Fixture Generation
- [ ] Auto-generate: choose format (League/Knockout/League+Knockout/Group+Knockout)
- [ ] Preview matches before confirming
- [ ] Manual mode: organizer picks Team A vs Team B for each match
- [ ] Calls Vercel `/api/fixtures/generate` or manual insert

### 8. Flutter — Team Logo
- [ ] Image picker (camera/gallery)
- [ ] Upload to Nhost Storage
- [ ] Update team metadata via Vercel `/api/teams/update-logo`
- [ ] Display in team cards

## Deferred to Phase 5
- Net Run Rate calculation
- Live score entry
- Advanced standings

## Files Modified/Created
(Will be logged here as work progresses)
