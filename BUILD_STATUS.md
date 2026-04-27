# PlayStats V2 — Build Status

**Last Updated:** 2026-04-07
**Architecture Doc:** `docs/architecture.md`
**UI Prototype:** `docs/ui-prototype.html`

---

## Project Overview

PlayStats is a mobile-first tournament management and live scoring platform for grassroots sports in India. Three sports: Cricket, Volleyball, Badminton.

**Architecture:** Read/Write Split
- **Reads** → Flutter direct to Nhost/Hasura (GraphQL + WebSocket subscriptions)
- **Writes** → Flutter through Vercel Node.js API routes (secrets live here)
- **Auth** → Firebase Phone OTP → Vercel exchanges for HS256 JWT → Hasura verifies JWT

---

## Credentials & Endpoints

### Nhost
| Key | Value |
|-----|-------|
| NHOST_SUBDOMAIN | `qedohrxhreilxusrwojw` |
| NHOST_REGION | `ap-south-1` |
| NHOST_ADMIN_SECRET | `admin_1234` |
| NHOST_JWT_SECRET | `02bbc1c295be35541e73248bdcca8c85890c8968c593eef3ffebaf6585bb8115` |
| NHOST_HASURA_ENDPOINT | `https://qedohrxhreilxusrwojw.hasura.ap-south-1.nhost.run/v1/graphql` |
| NHOST_BACKEND_URL | `https://qedohrxhreilxusrwojw.nhost.run` |
| Hasura Console | `https://qedohrxhreilxusrwojw.hasura.ap-south-1.nhost.run/console` |

### Firebase
| Key | Value |
|-----|-------|
| Project ID | `playstats-d5782` |
| Android App ID | `1:147579379404:android:72cb2489ce14f916c92c69` |
| iOS App ID | `1:147579379404:ios:0e8207d1471e1b8bc92c69` |
| Package/Bundle | `com.playstats.app` |
| Service Account | `docs/playstats-d5782-firebase-adminsdk-fbsvc-c5b25c0380.json` |
| FCM Server Key | **NOT YET OBTAINED** (needed for Phase 7) |
| Vercel Production URL | `https://vercel-api-eta-silk.vercel.app` |

### Internal
| Key | Value |
|-----|-------|
| INTERNAL_API_SECRET | `0f5dd5df3cd1eedc357c89b40dd5a235d8e13794bd5386d2cc7720cdf206f320` |

### All secrets stored in `.env` (gitignored)

---

## IMPORTANT: Hasura Naming Note

`public.users` table is exposed in Hasura GraphQL as **`app_users`** (not `users`) to avoid naming conflict with Nhost's built-in `auth.users` table. All GraphQL queries and Vercel API code must use `app_users` / `app_users_by_pk` etc.

---

## Phase Plan & Status

### Phase 0 — Nhost + Firebase Project Setup — COMPLETED
- [x] Nhost project created (ap-south-1 / qedohrxhreilxusrwojw)
- [x] Firebase project created (playstats-d5782)
- [x] google-services.json + GoogleService-Info.plist in docs/
- [x] Firebase service account JSON in docs/
- [x] JWT secret generated and set in Nhost (symmetric key)
- [x] INTERNAL_API_SECRET generated
- [x] .env file created with all values
- [x] .gitignore created
- [x] Project folder structure created

### Phase 1 — Database Schema — COMPLETED
- [x] All 12 tables created in PostgreSQL (sports, users, tournaments, tournament_admins, teams, players, matches, match_scores, points_table, user_tournament_follows, devices, notifications)
- [x] All 12 tables tracked in Hasura (users tracked as `app_users`)
- [x] 20 object relationships configured (FK → parent)
- [x] 14 array relationships configured (parent → children)
- [x] Trigger 1: shadow user linkage (on users INSERT)
- [x] Trigger 2: standings recalculation (on matches UPDATE to completed)
- [x] Sports seed data: Cricket, Volleyball, Badminton
- [x] All 13 indexes created
- [x] Public role permissions: SELECT on sports, tournaments(public), teams, matches, match_scores, players, points_table
- [x] User role permissions: full SELECT + INSERT/UPDATE/DELETE on own data
- [x] Verified: public role reads work, JWT auth works, permissions enforce correctly

### Phase 2 — Vercel API Project — COMPLETED
- [x] `lib/auth.ts` — JWT verify/sign (HS256, 15min expiry, Hasura claims)
- [x] `lib/hasura.ts` — Admin GraphQL client (uses NHOST_ADMIN_SECRET)
- [x] `lib/firebase-admin.ts` — Firebase Admin SDK init from env
- [x] `api/auth/exchange.ts` — Firebase token → custom JWT (new user + shadow user + returning user flows)
- [x] `api/scores/save.ts` — Save live score (upsert match_scores, TEXT scores for cricket)
- [x] `api/matches/complete.ts` — Complete match + fire-and-forget notification
- [x] `api/fixtures/generate.ts` — League, knockout, league_knockout, group_knockout formats
- [x] `api/teams/create.ts` — Create team with optional captain phone
- [x] `api/teams/add-player.ts` — Add player with shadow user creation
- [x] `api/teams/update-logo.ts` — Update team metadata.logo_url via JSONB
- [x] `api/tournaments/create.ts` — Create tournament + auto-add creator as admin
- [x] `api/tournaments/add-admin.ts` — Add admin by phone with shadow user
- [x] `api/notifications/send.ts` — FCM multicast + insert notification rows
- [x] TypeScript compiles with zero errors
- [x] GraphQL query shapes verified against live Hasura (all match)
- [x] npm dependencies installed
- [x] Deployed to Vercel production: `https://vercel-api-eta-silk.vercel.app`
- [x] All env vars set (NHOST_ADMIN_SECRET, NHOST_JWT_SECRET, NHOST_HASURA_ENDPOINT, NHOST_BACKEND_URL, INTERNAL_API_SECRET, FIREBASE_SERVICE_ACCOUNT)
- [x] Live tests pass: auth returns proper errors, JWT enforcement works, CORS preflight OK

### Phase 3 — Flutter Project Foundation — COMPLETED
- [x] Flutter project created (com.playstats.app) with all dependencies
- [x] 29 Dart files, zero analysis errors
- [x] Design system matching UI prototype: dark theme, sport-specific accent colors (amber/cyan/purple)
- [x] Auth flow: Phone entry → OTP verify → Firebase → Vercel exchange → JWT stored → home
- [x] Dashboard: header, sport switcher, stats grid, Live Now, My Matches sections
- [x] Tournaments: list with filter pills (Mine/All/Active/Upcoming/Finished), detail screen
- [x] Profile: hero banner, settings list, logout button
- [x] Create flow: 3-step slide-up panel (type → details → sport settings)
- [x] Bottom nav: Home/Tournaments/Profile with accent dot indicator
- [x] FAB: gradient accent button for create
- [x] Sport switching cascades accent colors globally via Riverpod
- [x] Mock data for dashboard/tournaments (before real API integration)
- [x] Core services: AppConfig, AuthService, GraphQLClient, VercelApiService
- **Firebase config files need to be placed** for OTP to work on device

### Phase 4 — Tournament & Team Management — COMPLETED
- [x] Create Tournament: full 3-step form (type → details → sport settings) for ALL 3 sports
- [x] All fields from UI prototype: name, dates, venue/city, organizer, category, team limits, rules upload
- [x] Sport-specific settings: cricket (ball/format/pitch/overs), volleyball (sets/court/points), badminton (type/court/shuttle/games)
- [x] Tournament list: real GraphQL data from Nhost, filter pills, pull-to-refresh, loading/error states
- [x] Tournament detail: 3 tabs (Matches/Teams/Standings), info strip, dropdown menu
- [x] Add Team panel: name, captain, phone, logo upload (image picker)
- [x] Add Player panel: phone search with autocomplete (real-time debounced search), auto-fill name
- [x] Fixture Generator: Auto mode (League/Knockout/League+KO/Group+KO) + Manual mode (pick matchups)
- [x] Dashboard: real stats/matches from Nhost (replaced all mock data)
- [x] Vercel API: updated tournaments/create (metadata), new players/search, fixtures manual mode, teams logo
- [x] GraphQL service helper for direct Nhost queries
- [x] Deployed Vercel API to production

### Phase 5 — Live Scoring + Offline Queue — NEXT UP
**Goal:** Score admin can enter live scores with offline support.
**Features:** Hive queue, connectivity detection, auto-flush on reconnect, score entry UI

### Phase 6 — Real-time Subscriptions — NOT STARTED
**Goal:** Spectators see live scores and standings update instantly.
**Features:** WebSocket subscriptions via Hasura, StreamProviders in Riverpod

### Phase 7 — Push Notifications — NOT STARTED
**Goal:** FCM push on match result.
**Requires:** FCM Server Key (not yet obtained from Firebase console)

### Phase 8 — Polish & Production Hardening — NOT STARTED
**Goal:** App ready for production.
**Features:** Hasura allow list, Sentry, error states, JWT refresh on 401, release build

---

## Current Folder Structure

```
playstats_2/
├── .env                          ← All secrets (gitignored)
├── .env.example                  ← Template
├── .gitignore
├── BUILD_STATUS.md               ← THIS FILE
├── PHASE_0_CHECKLIST.md
├── database/
│   ├── schema.sql                ← Complete SQL (12 tables, triggers, indexes)
│   ├── seed.sql                  ← Sports inserts
│   └── hasura-permissions.md     ← Permission setup guide
├── vercel-api/                   ← Phase 2 target
│   ├── api/
│   │   ├── auth/                 ← exchange.ts (to build)
│   │   ├── scores/               ← save.ts (to build)
│   │   ├── matches/              ← complete.ts (to build)
│   │   ├── fixtures/             ← generate.ts (to build)
│   │   ├── teams/                ← create.ts, add-player.ts, update-logo.ts (to build)
│   │   ├── tournaments/          ← create.ts, add-admin.ts (to build)
│   │   └── notifications/        ← send.ts (to build)
│   ├── lib/                      ← auth.ts, hasura.ts, firebase-admin.ts (to build)
│   ├── package.json
│   ├── tsconfig.json
│   └── vercel.json
├── docs/
│   ├── architecture.md           ← MASTER SPEC (read this for any phase)
│   ├── ui-prototype.html         ← UI design reference
│   ├── google-services.json      ← Firebase Android config
│   ├── GoogleService-Info.plist  ← Firebase iOS config
│   ├── playstats-d5782-firebase-adminsdk-*.json ← Service account
│   └── android+ios.txt           ← App IDs and notes
└── .claude/                      ← Agent configs (internal)
```

---

## Key Architecture Rules (from docs/architecture.md)

1. **Read/Write Split:** Reads → Nhost direct. Writes → Vercel.
2. **No secrets in Flutter:** NHOST_ADMIN_SECRET, JWT_SECRET, Firebase SA never in client.
3. **JWT flow:** Firebase OTP → Vercel /api/auth/exchange → HS256 JWT (15min) → Hasura verifies.
4. **Real-time = Hasura subscriptions.** No polling. No Timer.periodic(). No pull-to-refresh on live data.
5. **Offline queue:** Score saves always go to Hive first, then flush if online. Sequential flush only.
6. **Shadow users:** Players/admins added by phone before they sign up. Trigger 1 links on signup.
7. **Trigger 2:** Auto-recalculates points_table when match status → completed.
8. **`public.users` = `app_users` in GraphQL** (Nhost naming conflict workaround).

---

## Next Action

**Start Phase 2:** Build all Vercel API routes. Read `docs/architecture.md` Section 11 for full specs of every route.
