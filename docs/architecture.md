# PlayStats — Complete Architecture Reference V2

**Version:** 2.0  
**Date:** 2026-04-07  
**Status:** Canonical — Agent Build Target  
**Strategy:** Read/Write Split — Reads direct to Nhost, Writes through Vercel

---

## Table of Contents

1. [System Overview](#1-system-overview)
2. [The Core Architectural Decision — Read/Write Split](#2-the-core-architectural-decision)
3. [Tech Stack](#3-tech-stack)
4. [System Architecture Diagram](#4-system-architecture-diagram)
5. [Request Routing Rules](#5-request-routing-rules)
6. [Auth Flow](#6-auth-flow)
7. [Read Path — Direct to Nhost](#7-read-path)
8. [Write Path — Through Vercel](#8-write-path)
9. [Real-time Architecture](#9-real-time-architecture)
10. [Offline Architecture](#10-offline-architecture)
11. [Vercel API Routes — Complete Specification](#11-vercel-api-routes)
12. [Database Schema](#12-database-schema)
13. [Hasura Configuration](#13-hasura-configuration)
14. [Security Model](#14-security-model)
15. [Flutter Project Structure](#15-flutter-project-structure)
16. [Environment Variables](#16-environment-variables)
17. [Phase Build Plan](#17-phase-build-plan)

---

## 1. System Overview

### What PlayStats Is

PlayStats is a mobile-first tournament management and live scoring platform targeting grassroots and community sports in India. Three sports at launch: Cricket, Volleyball, Badminton.

Two distinct user types:
- **Tournament Organizers / Score Admins** — create tournaments, manage teams/players, enter live scores, complete matches.
- **Spectators / Players / Followers** — watch live scores in real time, follow tournaments, receive push notifications.

### The Four Systems

```
┌──────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐
│   FLUTTER    │   │   VERCEL     │   │    NHOST     │   │   FIREBASE   │
│    APP       │   │  (Writes)    │   │   (Reads)    │   │  (OTP+FCM)   │
│              │   │              │   │              │   │              │
│  iOS +       │   │  Node.js     │   │  PostgreSQL  │   │  Phone OTP   │
│  Android     │   │  API Routes  │   │  Hasura      │   │  FCM Push    │
│              │   │  (secrets    │   │  Storage     │   │              │
│              │   │   live here) │   │  (no secrets)│   │              │
└──────────────┘   └──────────────┘   └──────────────┘   └──────────────┘
```

---

## 2. The Core Architectural Decision

### Read/Write Split — Why and What It Means

**The Problem with Nhost Functions:**
Nhost Functions require a GitHub repository connection. There is no direct upload path. This is a hard platform constraint.

**The Solution:**
Move all write functions (which need secrets) to Vercel. Keep all reads going directly to Nhost/Hasura because reads do not need secrets — they are protected by JWT role permissions that Hasura enforces itself.

### What Goes Where

| Operation Type | Goes To | Why |
|---|---|---|
| GraphQL Queries (read data) | Nhost/Hasura directly | No secrets needed, JWT auth sufficient |
| GraphQL Subscriptions (real-time) | Nhost/Hasura directly | WebSocket, no secrets, JWT auth sufficient |
| File reads (team logos) | Nhost Storage directly | Public bucket, no secrets |
| Auth exchange | Vercel | Needs FIREBASE_SERVICE_ACCOUNT + NHOST_JWT_SECRET |
| Score saves | Vercel | Needs NHOST_ADMIN_SECRET |
| Match completion | Vercel | Needs NHOST_ADMIN_SECRET |
| Fixture generation | Vercel | Needs NHOST_ADMIN_SECRET |
| Team/Player creation | Vercel | Needs NHOST_ADMIN_SECRET |
| Notifications | Vercel | Needs FIREBASE_FCM_SERVER_KEY |
| File uploads | Nhost Storage directly | JWT auth sufficient |

### Why Reads Are Safe Without Vercel

Hasura enforces row-level permissions based on the JWT claims (`x-hasura-user-id`, `x-hasura-default-role`). A `public` user can only read public data. A `user` can only read their own private data. No admin secret is required to enforce these rules — Hasura does it automatically. The JWT itself (15-minute expiry, signed with `NHOST_JWT_SECRET`) is what authenticates the read request.

### Why Writes Must Go Through Vercel

Writes use `NHOST_ADMIN_SECRET` to bypass Hasura permission checks so the function can write to any row. This secret **cannot be in Flutter** (APK is reversible). Vercel environment variables are server-side only — never exposed to clients.

---

## 3. Tech Stack

### Complete Technology Inventory

| Layer | Technology | Version | Role |
|---|---|---|---|
| Mobile Shell | Flutter | 3.x | iOS + Android from single codebase |
| State Management | Flutter Riverpod | 2.4.x | Provider graph, StreamProviders for real-time |
| Phone OTP | Firebase Authentication | 5.3.x SDK | OTP delivery and verification only |
| Session / JWT | Custom HS256 JWT | — | Signed by Vercel `auth-exchange` route; all calls use this |
| Database | Nhost PostgreSQL | — | All application data |
| GraphQL API | Hasura GraphQL Engine | — | Auto-generated CRUD; permission layer; subscriptions |
| Real-time | Hasura GraphQL Subscriptions | — | WebSocket — live scores, standings, notifications |
| Write API | Vercel Node.js API Routes | — | All privileged writes; auth exchange; FCM dispatch |
| File Storage | Nhost Storage | — | Team logos (public), user avatars (private) |
| Push Notifications | Firebase Cloud Messaging (FCM) | — | Match result notifications; dispatched from Vercel |
| Offline Queue | Hive | 1.1.x Flutter | Persistent local queue for offline score saves |
| Network Detection | connectivity_plus | 6.0.x | Triggers queue flush on reconnect |
| HTTP Client | http | 1.2.x | Calling Vercel API routes from Flutter |
| Secure Storage | flutter_secure_storage | 9.2.x | Stores JWT + user ID on-device |
| Image Handling | image_picker + cached_network_image | — | Photo selection; cached remote image rendering |
| Crash Monitoring | Sentry Flutter SDK | 8.8.x | Exception capture, performance traces |
| Localisation | intl | 0.19.x | UTC timestamps → device timezone |
| Code Generation | build_runner + riverpod_generator + hive_generator | — | Riverpod providers + Hive type adapters |

---

## 4. System Architecture Diagram

```
╔═══════════════════════════════════════════════════════════════════════════╗
║                    FLUTTER APP  (iOS / Android)                           ║
║                                                                           ║
║  ┌─────────────┐  ┌──────────────────┐  ┌─────────────┐  ┌───────────┐  ║
║  │ Auth        │  │ GraphQL Client   │  │ Offline     │  │ FCM SDK   │  ║
║  │ Service     │  │ (Riverpod)       │  │ Queue       │  │ (token    │  ║
║  │ JWT mgmt    │  │                  │  │ (Hive)      │  │  only)    │  ║
║  └──────┬──────┘  └────┬──────┬──────┘  └──────┬──────┘  └───────────┘  ║
║         │              │      │                 │                         ║
╚═════════╪══════════════╪══════╪═════════════════╪═════════════════════════╝
          │              │      │                 │
          │         READS│  WS  │SUBSCRIPTIONS    │WRITES
          │         (JWT)│      │(JWT)            │(JWT)
          │              │      │                 │
          ▼              │      │                 ▼
  ┌───────────────┐      │      │       ╔═════════════════════════════════╗
  │   FIREBASE    │      │      │       ║     VERCEL  (Write API)         ║
  │               │      │      │       ║                                 ║
  │ Phone OTP     │      │      │       ║  /api/auth/exchange             ║
  │ (free tier)   │      │      │       ║  /api/scores/save               ║
  │               │      │      │       ║  /api/matches/complete          ║
  │ ← Flutter SDK │      │      │       ║  /api/fixtures/generate         ║
  │   OTP verify  │      │      │       ║  /api/teams/create              ║
  │               │      │      │       ║  /api/teams/add-player          ║
  │ Firebase ID   │      │      │       ║  /api/teams/update-logo         ║
  │ Token ──────► │      │      │       ║  /api/tournaments/add-admin     ║
  │   (POST to    │      │      │       ║  /api/notifications/send        ║
  │    Vercel     │      │      │       ║                                 ║
  │    /api/auth  │      │      │       ║  Secrets live here:             ║
  │    /exchange) │      │      │       ║  NHOST_ADMIN_SECRET ✓           ║
  │               │      │      │       ║  NHOST_JWT_SECRET ✓             ║
  └───────────────┘      │      │       ║  FIREBASE_SERVICE_ACCOUNT ✓     ║
          │              │      │       ║  FIREBASE_FCM_SERVER_KEY ✓      ║
          │              │      │       ╚══════════════╤══════════════════╝
          │              │      │                      │
          │              │      │       admin secret   │
          │              │      │       GraphQL calls  │
          │              ▼      ▼                      ▼
          │    ╔══════════════════════════════════════════════════════════╗
          │    ║              NHOST PLATFORM                             ║
          │    ║                                                         ║
          │    ║  ┌────────────────────────────────────────────────────┐ ║
          │    ║  │           HASURA GRAPHQL ENGINE                    │ ║
          │    ║  │                                                    │ ║
          │    ║  │  HTTPS:  /v1/graphql  ← queries + mutations       │ ║
          │    ║  │  WSS:    /v1/graphql  ← subscriptions             │ ║
          │    ║  │                                                    │ ║
          │    ║  │  Roles:  public (no JWT)  |  user (JWT)           │ ║
          │    ║  │  JWT verified via NHOST_JWT_SECRET                 │ ║
          │    ║  │  Allow List: enabled in production                 │ ║
          │    ║  └──────────────────────┬─────────────────────────────┘ ║
          │    ║                         │                               ║
          │    ║                         ▼                               ║
          │    ║  ┌────────────────────────────────────────────────────┐ ║
          │    ║  │             NHOST POSTGRESQL                       │ ║
          │    ║  │                                                    │ ║
          │    ║  │  users            sports          tournaments      │ ║
          │    ║  │  teams            matches          match_scores    │ ║
          │    ║  │  players          points_table     devices         │ ║
          │    ║  │  tournament_admins  user_tournament_follows        │ ║
          │    ║  │  notifications                                     │ ║
          │    ║  │                                                    │ ║
          │    ║  │  Trigger 1: shadow user linkage on signup          │ ║
          │    ║  │  Trigger 2: standings recalc on match complete     │ ║
          │    ║  └────────────────────────────────────────────────────┘ ║
          │    ║                                                         ║
          │    ║  ┌─────────────────────────┐                           ║
          │    ║  │  NHOST STORAGE          │                           ║
          │    ║  │  team-logos  (public)   │ ← Flutter uploads direct  ║
          │    ║  │  user-avatars (private) │   with JWT                ║
          │    ║  └─────────────────────────┘                           ║
          │    ╚══════════════════════════════════════════════════════════╝
          │
          │  FCM push dispatch (Vercel → Firebase)
          ▼
  ┌───────────────┐
  │   FIREBASE    │
  │   Cloud       │
  │   Messaging   │
  └───────────────┘

  Sentry ← Flutter SDK (crash reporting, performance)
```

---

## 5. Request Routing Rules

The Flutter app decides where each request goes based on a single rule:

```
Is this a READ?  →  Direct to Nhost/Hasura  (Authorization: Bearer JWT)
Is this a WRITE? →  Through Vercel API       (Authorization: Bearer JWT)
Is this OTP?     →  Firebase SDK             (Firebase API key)
```

### Complete Routing Table

| Flutter Action | Destination | Endpoint | Auth |
|---|---|---|---|
| Login — send OTP | Firebase SDK | Firebase Auth | Firebase API key |
| Login — verify OTP | Firebase SDK | Firebase Auth | Firebase API key |
| Auth exchange | Vercel | `POST /api/auth/exchange` | Firebase ID Token in body |
| Token refresh | Vercel | `POST /api/auth/exchange` | Firebase ID Token in body |
| Load tournaments list | Nhost/Hasura | GraphQL query | Bearer JWT |
| Load match details | Nhost/Hasura | GraphQL query | Bearer JWT |
| Load standings | Nhost/Hasura | GraphQL query | Bearer JWT |
| Watch live score | Nhost/Hasura | GraphQL subscription (WS) | JWT in WS params |
| Watch standings | Nhost/Hasura | GraphQL subscription (WS) | JWT in WS params |
| Create tournament | Vercel | `POST /api/tournaments/create` | Bearer JWT |
| Create team | Vercel | `POST /api/teams/create` | Bearer JWT |
| Add player | Vercel | `POST /api/teams/add-player` | Bearer JWT |
| Generate fixtures | Vercel | `POST /api/fixtures/generate` | Bearer JWT |
| Save live score | Vercel | `POST /api/scores/save` | Bearer JWT |
| Complete match | Vercel | `POST /api/matches/complete` | Bearer JWT |
| Add tournament admin | Vercel | `POST /api/tournaments/add-admin` | Bearer JWT |
| Upload team logo | Nhost Storage | `PUT /v1/storage/files/...` | Bearer JWT |
| Update logo URL | Vercel | `POST /api/teams/update-logo` | Bearer JWT |
| Update own profile | Nhost/Hasura | GraphQL mutation | Bearer JWT |
| Follow tournament | Nhost/Hasura | GraphQL mutation | Bearer JWT |
| Register FCM token | Nhost/Hasura | GraphQL mutation | Bearer JWT |
| Mark notification read | Nhost/Hasura | GraphQL mutation | Bearer JWT |

---

## 6. Auth Flow

### Overview

Firebase handles OTP delivery only. All session management uses a custom HS256 JWT signed by Vercel and verified by Hasura. The `NHOST_JWT_SECRET` is the shared signing/verification key configured in both Vercel environment variables and Hasura JWT Config.

### Step-by-Step Auth Flow

```
Flutter App                      Vercel                          PostgreSQL
     │               /api/auth/exchange                               │
     │                        │                                       │
     │  1. User enters phone (+91)                                    │
     │                        │                                       │
     │  2. Firebase.verifyPhoneNumber()                               │
     │     → Firebase SDK → Firebase servers                          │
     │     ← verificationId                                           │
     │                        │                                       │
     │  3. User enters 6-digit OTP                                    │
     │                        │                                       │
     │  4. Firebase.signInWithCredential()                            │
     │     → Firebase SDK → Firebase servers                          │
     │     ← firebaseIdToken (Google-signed JWT)                      │
     │                        │                                       │
     │  5. POST /api/auth/exchange                                    │
     │     body: { firebaseIdToken }                                  │
     │     ──────────────────────────────────────────────────────►    │
     │                        │                                       │
     │                   6. Firebase Admin SDK                        │
     │                      verifies firebaseIdToken                  │
     │                      extracts: phone_number                    │
     │                        │                                       │
     │                   7. GraphQL query (admin secret):             │
     │                      SELECT * FROM users                       │
     │                      WHERE mobile_number = phone               │
     │                        │ ──────────────────────────────────►   │
     │                        │ ◄── result ───────────────────────    │
     │                        │                                       │
     │                   ┌────┴──────────────────────────────┐        │
     │                   │  8A. RETURNING USER               │        │
     │                   │      use existing user UUID        │        │
     │                   │                                   │        │
     │                   │  8B. NEW USER (no shadow exists)  │        │
     │                   │      INSERT auth.users (admin)    │        │
     │                   │      INSERT public.users          │        │
     │                   │      (is_shadow = false)          │        │
     │                   │      Trigger 1 fires:             │        │
     │                   │      links tournament_admins      │        │
     │                   │      .phone → user_id             │        │
     │                   │                                   │        │
     │                   │  8C. NEW USER (shadow exists)     │        │
     │                   │      INSERT auth.users (admin)    │        │
     │                   │      UPDATE players.user_id       │        │
     │                   │      UPDATE tournament_admins     │        │
     │                   │        .user_id                   │        │
     │                   │      UPDATE teams.captain_user_id │        │
     │                   │      UPDATE public.users          │        │
     │                   │        SET id=real, shadow=false  │        │
     │                   └────┬──────────────────────────────┘        │
     │                        │ ──────────────────────────────────►   │
     │                        │                                       │
     │                   9. Sign HS256 JWT                            │
     │                      secret: NHOST_JWT_SECRET                  │
     │                      payload:                                  │
     │                        sub: userId                             │
     │                        exp: now + 15min                        │
     │                        https://hasura.io/jwt/claims: {         │
     │                          x-hasura-user-id: userId              │
     │                          x-hasura-default-role: "user"         │
     │                          x-hasura-allowed-roles: ["user"]      │
     │                        }                                       │
     │                        │                                       │
     │  10. Response: { accessToken, userId, expiresAt }              │
     │      ◄──────────────────────────────────────────────────────   │
     │                        │                                       │
     │  11. flutter_secure_storage.write:                             │
     │      playstats_access_token = accessToken                      │
     │      playstats_user_id = userId                                │
     │      playstats_token_expires = expiresAt                       │
     │                        │                                       │
     │  12. All GraphQL (Nhost) and all Vercel calls:                 │
     │      Authorization: Bearer {accessToken}                       │
     │                        │                                       │
     │  TOKEN REFRESH (silent, on 401 or expiry):                     │
     │  13. Firebase.currentUser.getIdToken(forceRefresh: true)       │
     │      → Firebase (no OTP — silent)                              │
     │      POST /api/auth/exchange with new Firebase token           │
     │      ← new 15-min Nhost JWT                                    │
     │      Store new JWT, retry original request                     │
```

### Token Lifecycle

| Event | Action |
|---|---|
| First OTP success | Exchange Firebase token → store Nhost JWT |
| App restart | Read JWT from secure storage; if >2 min remaining, restore session |
| JWT expired on restart | Firebase silent refresh → exchange → new JWT |
| 401 on any request | Same silent refresh flow; original request retried once |
| Sign out | `Firebase.signOut()` + `secureStorage.deleteAll()` + clear Riverpod state |

---

## 7. Read Path

### How Flutter Reads Data (Direct to Nhost)

```dart
// Flutter GraphQL client setup
final nhostGraphQLClient = GraphQLClient(
  link: Link.split(
    (request) => request.isSubscription,
    WebSocketLink(
      'wss://{NHOST_SUBDOMAIN}.hasura.{NHOST_REGION}.nhost.run/v1/graphql',
      config: SocketClientConfig(
        initialPayload: () async => {
          'headers': {'Authorization': 'Bearer ${await authService.getToken()}'}
        },
      ),
    ),
    HttpLink(
      'https://{NHOST_SUBDOMAIN}.hasura.{NHOST_REGION}.nhost.run/v1/graphql',
      defaultHeaders: {'Authorization': 'Bearer ${await authService.getToken()}'},
    ),
  ),
  cache: GraphQLCache(),
);
```

**No Nhost SDK wrapper is needed.** The standard `graphql_flutter` package connects directly to the Hasura endpoint. The JWT in the `Authorization` header is all Hasura needs.

### Read Examples

```graphql
# Load tournament list (public role — no JWT needed)
query GetPublicTournaments {
  tournaments(where: { is_public: { _eq: true } }, order_by: { created_at: desc }) {
    id name sport { name } status created_by format
    teams_aggregate { aggregate { count } }
  }
}

# Load live score (user or public role)
query GetLiveScore($matchId: uuid!) {
  match_scores(where: { match_id: { _eq: $matchId }, is_current: { _eq: true } }) {
    innings_or_set team_a_score team_b_score live_note updated_at
  }
  matches_by_pk(id: $matchId) {
    status team_a { name metadata } team_b { name metadata }
  }
}

# Load own notifications (user role — Hasura filters to own rows automatically)
query GetMyNotifications {
  notifications(order_by: { created_at: desc }, limit: 50) {
    id title body is_read created_at
  }
}
```

---

## 8. Write Path

### How Flutter Writes Data (Through Vercel)

```dart
// Flutter write service
class VercelApiService {
  final String baseUrl = const String.fromEnvironment('VERCEL_API_BASE_URL');
  
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final token = await authService.getToken();
    final response = await http.post(
      Uri.parse('$baseUrl$path'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    if (response.statusCode == 401) {
      await authService.refreshToken();
      return post(path, body); // retry once
    }
    return jsonDecode(response.body);
  }
}
```

### Vercel Route Handler Pattern

Every Vercel route follows this exact pattern:

```typescript
// /api/scores/save/index.ts
import type { VercelRequest, VercelResponse } from '@vercel/node';
import { verifyJWT } from '../../lib/auth';
import { hasuraAdmin } from '../../lib/hasura';

export default async function handler(req: VercelRequest, res: VercelResponse) {
  if (req.method !== 'POST') return res.status(405).json({ error: 'Method not allowed' });

  // 1. Verify JWT — extract userId
  const userId = await verifyJWT(req.headers.authorization);
  if (!userId) return res.status(401).json({ error: 'Unauthorized' });

  // 2. Parse and validate body
  const { matchId, inningsOrSet, teamAScore, teamBScore, liveNote } = req.body;
  if (!matchId || inningsOrSet === undefined) {
    return res.status(400).json({ error: 'Missing required fields' });
  }

  // 3. Authorization check — is this user allowed to score this match?
  const match = await hasuraAdmin.query(CHECK_MATCH_ADMIN, { matchId, userId });
  if (!match) return res.status(403).json({ error: 'Forbidden' });

  // 4. Execute write with admin secret
  await hasuraAdmin.mutate(UPSERT_SCORE, { matchId, inningsOrSet, teamAScore, teamBScore, liveNote });

  return res.status(200).json({ success: true });
}
```

---

## 9. Real-time Architecture

### Subscription Map

| Subscription Provider | Hasura Table Watched | Who Consumes |
|---|---|---|
| `liveScoreProvider(matchId)` | `match_scores` | Spectator screen, score admin screen |
| `liveStandingsProvider(tournamentId)` | `points_table` | Standings screen |
| `matchStatusProvider(matchId)` | `matches` | Fixture list, bracket screen |
| `notificationsProvider(userId)` | `notifications` | Bell badge, notifications screen |

### WebSocket Connection

```
Flutter (graphql_flutter WebSocketLink)
  │
  └─ wss://{subdomain}.hasura.{region}.nhost.run/v1/graphql
      │
      │  Connection init: { headers: { Authorization: "Bearer JWT" } }
      │
      ├─ Channel: liveScore(matchId: "abc123")
      ├─ Channel: liveStandings(tournamentId: "xyz")
      └─ Channel: notifications(userId: "me")

One persistent WebSocket. All subscriptions multiplexed over it.
Riverpod disposes subscription when widget leaves screen. No leaks.
```

### Live Score Subscription

```graphql
subscription LiveScore($matchId: uuid!) {
  match_scores(
    where: { match_id: { _eq: $matchId }, is_current: { _eq: true } }
    order_by: { innings_or_set: asc }
  ) {
    innings_or_set
    team_a_score
    team_b_score
    live_note
    updated_at
  }
  matches_by_pk(id: $matchId) {
    status
    winner_team_id
    team_a { name metadata }
    team_b { name metadata }
  }
}
```

### Standings Real-time Path

```
Admin calls POST /api/matches/complete (Vercel)
  → Vercel uses admin secret to:
      UPDATE matches SET status='completed', winner_team_id=X
  → PostgreSQL Trigger 2 fires:
      DELETE FROM points_table WHERE tournament_id = X
      INSERT INTO points_table ... (recalculated from all completed matches)
  → Hasura detects INSERT events on points_table
  → Pushes to all liveStandingsProvider(tournamentId: X) subscribers
  → Flutter widgets rebuild with new standings
  → Zero manual refresh. Zero polling.
```

### Zero-Polling Rule

These are **forbidden**:
- `Timer.periodic()` for any live data
- Pull-to-refresh on live score or standings screens  
- `Future.delayed()` used to re-fetch data

Real-time = Hasura subscription. Always.

---

## 10. Offline Architecture

### Design Principle: Enqueue Always, Flush If Online

The save-score flow **always** writes to Hive first. Then immediately flushes if online. Online and offline code paths are identical.

```
Save Score Flow:
  1. Check queue size (limit: 50 entries)
  2. ALWAYS enqueue to Hive:
       { id: UUID, matchId, inningsOrSet, teamAScore, teamBScore,
         liveNote, status, queuedAt, isSynced: false }
  3. Check connectivity:
       ONLINE  → flushQueue() immediately
       OFFLINE → toast "Saved offline (N pending)"
```

### Hive Data Model

```dart
@HiveType(typeId: 0)
class QueuedScoreEntry extends HiveObject {
  @HiveField(0) String   id;            // UUID — idempotency key
  @HiveField(1) String   matchId;
  @HiveField(2) int      inningsOrSet;
  @HiveField(3) String?  teamAScore;
  @HiveField(4) String?  teamBScore;
  @HiveField(5) String?  liveNote;
  @HiveField(6) String   status;        // 'live' | 'completed'
  @HiveField(7) DateTime queuedAt;
  @HiveField(8) bool     isSynced;
}
```

### Queue Flush Algorithm

```
flushQueue():
  pending = hive.getPending() sorted by queuedAt ASC
  
  for each entry in pending — SEQUENTIAL (never parallel):
    try:
      POST /api/scores/save (Vercel) with entry
      markSynced(entry) in Hive
    catch "match already completed":
      markSynced(entry)   // server state correct, discard
    catch network error:
      break               // stop; retry on next reconnect
    catch other:
      Sentry.capture(error)
      break

Why sequential: match_scores has UNIQUE(match_id, innings_or_set).
Parallel upserts race on same key. Sequential preserves cricket innings order.
```

### Reconnect Trigger

```dart
// ConnectivityProvider (Riverpod StreamProvider)
final connectivityProvider = StreamProvider<ConnectivityResult>((ref) {
  return Connectivity().onConnectivityChanged;
});

// In OfflineQueueNotifier
ref.listen(connectivityProvider, (_, next) {
  if (next.value == ConnectivityResult.wifi || 
      next.value == ConnectivityResult.mobile) {
    flushQueue();
  }
});
```

---

## 11. Vercel API Routes — Complete Specification

### Project Structure

```
vercel-api/
├── api/
│   ├── auth/
│   │   └── exchange.ts          ← Firebase token → Nhost JWT
│   ├── scores/
│   │   └── save.ts              ← Save live score
│   ├── matches/
│   │   └── complete.ts          ← Complete match + trigger standings
│   ├── fixtures/
│   │   └── generate.ts          ← Auto-generate tournament fixtures
│   ├── teams/
│   │   ├── create.ts            ← Create team in tournament
│   │   ├── add-player.ts        ← Add player to team
│   │   └── update-logo.ts       ← Update team logo URL in DB
│   ├── tournaments/
│   │   ├── create.ts            ← Create tournament
│   │   └── add-admin.ts         ← Add tournament admin
│   └── notifications/
│       └── send.ts              ← FCM push dispatch
├── lib/
│   ├── auth.ts                  ← JWT verify/sign utilities
│   ├── hasura.ts                ← Admin GraphQL client
│   └── firebase-admin.ts        ← Firebase Admin SDK init
├── package.json
├── tsconfig.json
└── vercel.json
```

### `/api/auth/exchange.ts` — Full Specification

**Method:** `POST`  
**Auth:** Firebase ID Token in body (not JWT — user has no JWT yet)  
**Body:** `{ firebaseIdToken: string }`  
**Response:** `{ accessToken: string, userId: string, expiresAt: number }`

**Logic:**
1. Verify `firebaseIdToken` with Firebase Admin SDK → extract `phone_number`
2. Query `public.users` by `mobile_number`
3. If returning user → use existing UUID
4. If new user, no shadow → create `auth.users` + `public.users` (admin secret)
5. If new user, shadow exists → create `auth.users`, update all FKs to real UUID, set `is_shadow=false`
6. Sign HS256 JWT with `NHOST_JWT_SECRET`, 15-minute expiry
7. Return `{ accessToken, userId, expiresAt }`

### `/api/scores/save.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ matchId, inningsOrSet, teamAScore, teamBScore, liveNote?, status }`  
**Response:** `{ success: true }`

**Logic:**
1. Verify JWT → extract `userId`
2. Query: is `userId` the creator or a `tournament_admin` for this match's tournament?
3. If `match.status === 'upcoming'` → UPDATE matches SET `status='live'`
4. UPSERT `match_scores` ON CONFLICT `(match_id, innings_or_set)` DO UPDATE
5. Return `{ success: true }`

### `/api/matches/complete.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ matchId, winnerTeamId, resultDescription }`  
**Response:** `{ success: true }`

**Logic:**
1. Verify JWT → extract `userId`
2. Authorization check: is `userId` admin for this match?
3. UPSERT `match_scores` with `result = resultDescription`
4. UPDATE `matches` SET `status='completed'`, `winner_team_id=winnerTeamId`
5. PostgreSQL Trigger 2 fires automatically — no action needed in function
6. Call `send-notification` route (fire and forget) for match result push
7. Return `{ success: true }`

### `/api/fixtures/generate.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ tournamentId, format: 'league'|'knockout'|'league_knockout'|'group_knockout', options: {} }`  
**Response:** `{ success: true, matchesCreated: number }`

**Logic:**
1. Verify JWT → check ownership of tournament
2. Fetch all teams in tournament
3. Generate fixtures based on format:
   - `league`: round-robin, 1 or 2 rounds
   - `knockout`: random or seeded bracket
   - `league_knockout`: league phase → top N advance to bracket
   - `group_knockout`: split into groups → round-robin → group winners advance
4. Bulk INSERT into `matches` using admin secret
5. Return count of matches created

### `/api/teams/create.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ tournamentId, name, captainPhone? }`  
**Response:** `{ teamId: string }`

**Logic:**
1. Verify JWT → check ownership/admin of tournament
2. If `captainPhone` provided: find or create shadow user for that phone
3. INSERT into `teams` with `tournament_id`, `name`, `captain_user_id`
4. Return `{ teamId }`

### `/api/teams/add-player.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ teamId, phone, name, jerseyNumber? }`  
**Response:** `{ playerId: string }`

**Logic:**
1. Verify JWT → check admin of team's tournament
2. Look up user by `mobile_number`; if not found: INSERT shadow user (`is_shadow=true`)
3. INSERT into `players` with `team_id`, `user_id`, `name`, `jersey_number`
4. Return `{ playerId }`

### `/api/teams/update-logo.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ teamId, logoUrl }`  
**Response:** `{ success: true }`

**Logic:**
1. Verify JWT → check admin of team's tournament
2. UPDATE `teams` SET `metadata = jsonb_set(metadata, '{logo_url}', logoUrl)` using admin secret
3. (Direct team row updates are blocked for the `user` Hasura role — must use admin)
4. Return `{ success: true }`

### `/api/tournaments/create.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ name, sportId, format, isPublic, startDate, endDate }`  
**Response:** `{ tournamentId: string }`

**Logic:**
1. Verify JWT → extract `userId` (creator)
2. INSERT into `tournaments` with `created_by = userId`
3. INSERT into `tournament_admins` with creator as first admin
4. Return `{ tournamentId }`

### `/api/tournaments/add-admin.ts` — Full Specification

**Method:** `POST`  
**Auth:** Bearer JWT  
**Body:** `{ tournamentId, phone }`  
**Response:** `{ success: true }`

**Logic:**
1. Verify JWT → check ownership of tournament
2. Find user by phone; if not found: INSERT shadow user
3. INSERT into `tournament_admins`
4. Return `{ success: true }`

### `/api/notifications/send.ts` — Full Specification

**Method:** `POST` (internal — called by other Vercel routes only)  
**Auth:** Internal secret header `x-internal-secret`  
**Body:** `{ tournamentId, title, body, data? }`  
**Response:** `{ success: true, sent: number }`

**Logic:**
1. Verify internal secret
2. Query `devices` table for all `user_id`s following `tournamentId`
3. Collect FCM tokens from device rows
4. Firebase Admin SDK: `messaging.sendMulticast({ tokens, notification: { title, body }, data })`
5. INSERT into `notifications` table for each recipient
6. Return `{ success: true, sent: count }`

### Shared Library: `lib/auth.ts`

```typescript
import jwt from 'jsonwebtoken';

const JWT_SECRET = process.env.NHOST_JWT_SECRET!;

export async function verifyJWT(authHeader?: string): Promise<string | null> {
  if (!authHeader?.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7);
  try {
    const payload = jwt.verify(token, JWT_SECRET) as any;
    return payload.sub; // userId
  } catch {
    return null;
  }
}

export function signJWT(userId: string): { token: string; expiresAt: number } {
  const expiresAt = Math.floor(Date.now() / 1000) + 900; // 15 min
  const token = jwt.sign(
    {
      sub: userId,
      iat: Math.floor(Date.now() / 1000),
      exp: expiresAt,
      'https://hasura.io/jwt/claims': {
        'x-hasura-user-id': userId,
        'x-hasura-default-role': 'user',
        'x-hasura-allowed-roles': ['user'],
      },
    },
    JWT_SECRET,
    { algorithm: 'HS256' }
  );
  return { token, expiresAt };
}
```

### Shared Library: `lib/hasura.ts`

```typescript
const HASURA_ENDPOINT = process.env.NHOST_HASURA_ENDPOINT!;
const ADMIN_SECRET = process.env.NHOST_ADMIN_SECRET!;

export const hasuraAdmin = {
  async query<T>(query: string, variables: object): Promise<T> {
    const res = await fetch(HASURA_ENDPOINT, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-hasura-admin-secret': ADMIN_SECRET,
      },
      body: JSON.stringify({ query, variables }),
    });
    const json = await res.json();
    if (json.errors) throw new Error(json.errors[0].message);
    return json.data;
  },
  async mutate<T>(mutation: string, variables: object): Promise<T> {
    return this.query<T>(mutation, variables);
  },
};
```

### `vercel.json`

```json
{
  "version": 2,
  "functions": {
    "api/**/*.ts": {
      "runtime": "@vercel/node"
    }
  },
  "headers": [
    {
      "source": "/api/(.*)",
      "headers": [
        { "key": "Access-Control-Allow-Origin", "value": "*" },
        { "key": "Access-Control-Allow-Methods", "value": "POST, OPTIONS" },
        { "key": "Access-Control-Allow-Headers", "value": "Authorization, Content-Type" }
      ]
    }
  ]
}
```

---

## 12. Database Schema

### Complete SQL — Run on Nhost PostgreSQL

```sql
-- Enable UUID generation
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- SPORTS
CREATE TABLE sports (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL UNIQUE,
  score_type    TEXT NOT NULL DEFAULT 'text' CHECK (score_type IN ('text', 'integer')),
  score_schema  JSONB NOT NULL DEFAULT '{}',
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed sports
INSERT INTO sports (name, score_type, score_schema) VALUES
  ('Cricket', 'text', '{"fields": ["runs", "wickets", "overs"], "live_note_template": "Need {runs} runs in {balls} balls"}'),
  ('Volleyball', 'integer', '{"fields": ["sets_won"], "max_sets": 5, "points_to_win_set": 25}'),
  ('Badminton', 'integer', '{"fields": ["sets_won"], "max_sets": 3, "points_to_win_set": 21}');

-- USERS (mirrors auth.users + extends with app fields)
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

-- TOURNAMENTS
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

-- TOURNAMENT ADMINS (organizers with score-entry access)
CREATE TABLE tournament_admins (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  user_id         UUID REFERENCES users(id),
  phone           TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(tournament_id, user_id)
);

-- TEAMS (tournament-scoped — same team can exist in multiple tournaments)
CREATE TABLE teams (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  captain_user_id UUID REFERENCES users(id),
  metadata        JSONB NOT NULL DEFAULT '{}',  -- logo_url, jersey_color, etc
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- PLAYERS
CREATE TABLE players (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  team_id        UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
  user_id        UUID REFERENCES users(id),
  name           TEXT NOT NULL,
  jersey_number  SMALLINT,
  metadata       JSONB NOT NULL DEFAULT '{}',
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- MATCHES
CREATE TABLE matches (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  team_a_id       UUID NOT NULL REFERENCES teams(id),
  team_b_id       UUID NOT NULL REFERENCES teams(id),
  status          TEXT NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'live', 'completed')),
  winner_team_id  UUID REFERENCES teams(id),
  round           TEXT,           -- 'QF', 'SF', 'Final', 'League', 'Group A', etc
  match_number    SMALLINT,
  scheduled_at    TIMESTAMPTZ,
  venue           TEXT,
  metadata        JSONB NOT NULL DEFAULT '{}',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- MATCH SCORES (one row per innings/set)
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

-- POINTS TABLE (materialized — written by Trigger 2, never by application)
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

-- USER TOURNAMENT FOLLOWS
CREATE TABLE user_tournament_follows (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  tournament_id   UUID NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, tournament_id)
);

-- DEVICES (FCM tokens)
CREATE TABLE devices (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  fcm_token  TEXT NOT NULL,
  platform   TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, fcm_token)
);

-- NOTIFICATIONS
CREATE TABLE notifications (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  tournament_id   UUID REFERENCES tournaments(id),
  title           TEXT NOT NULL,
  body            TEXT NOT NULL,
  is_read         BOOLEAN NOT NULL DEFAULT false,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- INDEXES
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
```

### Trigger 1 — Shadow User Linkage

```sql
-- Fires when a new row is inserted into public.users with is_shadow=false
-- Links any tournament_admin records that were created with phone only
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
```

### Trigger 2 — Standings Recalculation

```sql
-- Fires when a match row is updated to status='completed'
-- Recalculates points_table from scratch for the tournament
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
```

---

## 13. Hasura Configuration

### JWT Config (Hasura Console → Settings → JWT Config)

```json
{
  "type": "HS256",
  "key": "<NHOST_JWT_SECRET — same value as Vercel env var>"
}
```

### Permission Rules — Per Role Per Table

**`public` role (unauthenticated):**

| Table | SELECT Filter | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| sports | ALL rows | ✗ | ✗ | ✗ |
| tournaments | `is_public: true` | ✗ | ✗ | ✗ |
| teams | ALL | ✗ | ✗ | ✗ |
| matches | ALL | ✗ | ✗ | ✗ |
| match_scores | ALL | ✗ | ✗ | ✗ |
| players | ALL | ✗ | ✗ | ✗ |
| points_table | ALL | ✗ | ✗ | ✗ |
| users | ✗ | ✗ | ✗ | ✗ |
| notifications | ✗ | ✗ | ✗ | ✗ |
| devices | ✗ | ✗ | ✗ | ✗ |
| user_tournament_follows | ✗ | ✗ | ✗ | ✗ |
| tournament_admins | ✗ | ✗ | ✗ | ✗ |

**`user` role (authenticated, JWT present):**

| Table | SELECT Filter | INSERT Rule | UPDATE Rule | DELETE Rule |
|---|---|---|---|---|
| sports | ALL | ✗ | ✗ | ✗ |
| tournaments | ALL public OR `created_by = x-hasura-user-id` | `created_by = x-hasura-user-id` | Own rows only | ✗ |
| teams | ALL | ✗ (via Vercel) | ✗ (via Vercel) | ✗ |
| matches | ALL | ✗ (via Vercel) | ✗ (via Vercel) | ✗ |
| match_scores | ALL | ✗ (via Vercel) | ✗ (via Vercel) | ✗ |
| players | ALL | ✗ (via Vercel) | ✗ (via Vercel) | ✗ |
| points_table | ALL | ✗ (Trigger 2 only) | ✗ | ✗ |
| users | Own row only | ✗ | Own row only (name, handle, avatar_url) | ✗ |
| notifications | `user_id = x-hasura-user-id` | ✗ | `is_read` only, own rows | ✗ |
| devices | `user_id = x-hasura-user-id` | `user_id = x-hasura-user-id` | Own rows | Own rows |
| user_tournament_follows | `user_id = x-hasura-user-id` | `user_id = x-hasura-user-id` | ✗ | Own rows |
| tournament_admins | `tournament_id` in own tournaments | ✗ (via Vercel) | ✗ | ✗ |

### Hasura Allow List (Production)

Enable in production. Register all GraphQL operations used by Flutter during development phase. Blocks arbitrary query injection from compromised clients.

---

## 14. Security Model

### Secret Boundary — Hard Rules

| Secret | Lives In | Never In |
|---|---|---|
| `NHOST_ADMIN_SECRET` | Vercel env vars | Flutter, APK, git |
| `NHOST_JWT_SECRET` | Vercel env vars + Hasura JWT Config | Flutter, APK, git |
| `FIREBASE_SERVICE_ACCOUNT` | Vercel env vars | Flutter, APK, git |
| `FIREBASE_FCM_SERVER_KEY` | Vercel env vars | Flutter, APK, git |
| `INTERNAL_API_SECRET` | Vercel env vars | Anywhere else |
| `NHOST_SUBDOMAIN` | Flutter `--dart-define` | git plain text |
| `NHOST_REGION` | Flutter `--dart-define` | git plain text |
| `SENTRY_DSN` | Flutter `--dart-define` | git plain text |
| `VERCEL_API_BASE_URL` | Flutter `--dart-define` | git plain text |

Flutter `--dart-define` values are in the binary but are not admin credentials — they are endpoints and public identifiers. Extracting them gives an attacker only the Hasura endpoint, which they can find anyway. It does not give them write access because all writes go through Vercel which checks the JWT.

### JWT Flow Security

```
Attacker extracts Nhost subdomain from APK
  → Can call Hasura directly
  → Without JWT: public role only (read public data — acceptable)
  → With forged JWT: impossible without NHOST_JWT_SECRET (Vercel only)
  → With stolen valid JWT: 15-minute window, then expired
  → With stolen valid JWT on Vercel write route: can write only what
    the real user can write (Vercel checks tournament ownership)
```

### CORS on Vercel

All API routes require `Authorization: Bearer JWT` header. CORS is configured to accept requests from any origin (mobile app). The JWT is the authentication boundary, not the origin.

---

## 15. Flutter Project Structure

```
lib/
├── main.dart
├── app.dart
├── core/
│   ├── config/
│   │   └── app_config.dart           ← VERCEL_API_BASE_URL, NHOST config
│   ├── auth/
│   │   ├── auth_service.dart          ← JWT storage, refresh logic
│   │   └── auth_provider.dart         ← Riverpod auth state
│   ├── graphql/
│   │   └── graphql_client.dart        ← Nhost/Hasura client setup
│   ├── api/
│   │   └── vercel_api_service.dart    ← Write API wrapper
│   └── offline/
│       ├── offline_queue_service.dart ← Hive queue + flush
│       └── queued_score_entry.dart    ← Hive type adapter
├── features/
│   ├── auth/
│   │   ├── screens/
│   │   │   ├── phone_entry_screen.dart
│   │   │   └── otp_verification_screen.dart
│   │   └── providers/
│   ├── tournaments/
│   │   ├── screens/
│   │   │   ├── tournament_list_screen.dart
│   │   │   ├── tournament_detail_screen.dart
│   │   │   └── create_tournament_screen.dart
│   │   ├── providers/
│   │   └── widgets/
│   ├── matches/
│   │   ├── screens/
│   │   │   ├── fixture_list_screen.dart
│   │   │   ├── live_score_screen.dart     ← subscription
│   │   │   └── score_entry_screen.dart    ← Vercel write
│   │   ├── providers/
│   │   └── widgets/
│   ├── teams/
│   │   ├── screens/
│   │   │   ├── team_management_screen.dart
│   │   │   └── add_player_screen.dart
│   │   └── providers/
│   ├── standings/
│   │   ├── screens/
│   │   │   └── standings_screen.dart     ← subscription
│   │   └── providers/
│   ├── profile/
│   │   ├── screens/
│   │   │   └── profile_screen.dart
│   │   └── providers/
│   └── notifications/
│       ├── screens/
│       │   └── notifications_screen.dart ← subscription
│       └── providers/
└── shared/
    ├── widgets/
    ├── theme/
    └── utils/
```

### Key Riverpod Providers

```dart
// Auth state
final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>

// GraphQL client — single instance, JWT injected
final graphqlClientProvider = Provider<GraphQLClient>

// Write API service
final vercelApiProvider = Provider<VercelApiService>

// Offline queue
final offlineQueueProvider = StateNotifierProvider<OfflineQueueNotifier, QueueState>

// Real-time subscriptions
final liveScoreProvider = StreamProvider.family<LiveScore, String>  // String = matchId
final liveStandingsProvider = StreamProvider.family<List<Standing>, String>  // String = tournamentId
final matchStatusProvider = StreamProvider.family<MatchStatus, String>
final notificationsProvider = StreamProvider<List<Notification>>

// Queries (future-based, not real-time)
final tournamentListProvider = FutureProvider<List<Tournament>>
final tournamentDetailProvider = FutureProvider.family<Tournament, String>
```

---

## 16. Environment Variables

### Vercel Environment Variables (Server — never exposed)

```
NHOST_ADMIN_SECRET=<from Nhost dashboard>
NHOST_JWT_SECRET=<generate: openssl rand -hex 32>
NHOST_HASURA_ENDPOINT=https://<subdomain>.hasura.<region>.nhost.run/v1/graphql
FIREBASE_SERVICE_ACCOUNT=<JSON string of service account>
FIREBASE_FCM_SERVER_KEY=<from Firebase console>
NHOST_BACKEND_URL=https://<subdomain>.nhost.run
INTERNAL_API_SECRET=<generate: openssl rand -hex 32>
```

### Flutter `--dart-define` (Client — in binary, not secrets)

```
VERCEL_API_BASE_URL=https://<your-vercel-project>.vercel.app
NHOST_SUBDOMAIN=<your-nhost-subdomain>
NHOST_REGION=<your-nhost-region>
SENTRY_DSN=<from Sentry project>
```

### Hasura Console Settings

```
JWT Config: { "type": "HS256", "key": "<same NHOST_JWT_SECRET>" }
Admin Secret: <same NHOST_ADMIN_SECRET>
```

---

## 17. Phase Build Plan

The agent must build in the following sequence. Each phase has clear entry criteria, deliverables, and verification steps. **Do not start a phase until all verification steps of the previous phase pass.**

---

### Phase 0 — Nhost + Firebase Project Setup

**Goal:** All external services provisioned and configured. No code written yet.

**Steps:**
1. Create Nhost project. Note: `NHOST_SUBDOMAIN`, `NHOST_REGION`, `NHOST_ADMIN_SECRET`
2. In Nhost Dashboard → Hasura → Settings → JWT Config: set `{ "type": "HS256", "key": "<NHOST_JWT_SECRET>" }`
3. Create Firebase project. Enable Phone Authentication. Enable FCM.
4. Download Firebase service account JSON. Download `google-services.json` (Android) and `GoogleService-Info.plist` (iOS).
5. Generate `NHOST_JWT_SECRET`: `openssl rand -hex 32`
6. Store all secrets in a local `.env` file (gitignored).

**Verification:**
- Nhost Dashboard shows project running
- Hasura Console accessible at `https://<subdomain>.hasura.<region>.nhost.run/console`
- Firebase console shows Phone Auth enabled

---

### Phase 1 — Database Schema

**Goal:** All tables, triggers, indexes, and seed data in PostgreSQL.

**Steps:**
1. In Nhost Dashboard → Hasura Console → SQL tab: run the complete SQL from Section 12.
2. Verify Hasura auto-generated GraphQL types for all tables.
3. Set Hasura permissions for `public` and `user` roles per Section 13.

**Verification:**
- All 12 tables visible in Hasura Console
- GraphQL Explorer can query `sports` without JWT (public role)
- GraphQL Explorer blocks INSERT on `sports` without admin secret
- Trigger 1 and Trigger 2 exist in `pg_trigger` system view

---

### Phase 2 — Vercel API Project

**Goal:** All write routes deployed to Vercel and callable.

**Steps:**
1. Create `vercel-api/` project structure from Section 11.
2. Implement `lib/auth.ts`, `lib/hasura.ts`, `lib/firebase-admin.ts`.
3. Implement `/api/auth/exchange.ts` first — this is the gate for everything else.
4. Deploy to Vercel: `vercel deploy`
5. Set all Vercel environment variables from Section 16.
6. Implement remaining routes: `save`, `complete`, `generate`, `create-team`, `add-player`, `update-logo`, `create-tournament`, `add-admin`, `send-notification`.
7. Redeploy.

**Verification:**
- `POST <VERCEL_URL>/api/auth/exchange` with a valid Firebase ID token returns `{ accessToken, userId, expiresAt }`
- `POST <VERCEL_URL>/api/auth/exchange` with invalid token returns `401`
- JWT returned can be decoded (jwt.io) and shows correct `x-hasura-user-id` and claims
- JWT accepted by Hasura: use it in Hasura Console to run a user-role query

---

### Phase 3 — Flutter Project Foundation

**Goal:** Flutter app boots, auth flow works end to end, JWT stored.

**Steps:**
1. Create Flutter project: `flutter create playstats`
2. Add dependencies to `pubspec.yaml`:
   ```yaml
   dependencies:
     flutter_riverpod: ^2.4.0
     riverpod_annotation: ^2.3.0
     graphql_flutter: ^5.1.2
     firebase_core: ^3.0.0
     firebase_auth: ^5.3.0
     firebase_messaging: ^15.0.0
     flutter_secure_storage: ^9.2.0
     hive: ^1.1.0
     hive_flutter: ^1.1.0
     connectivity_plus: ^6.0.0
     http: ^1.2.0
     image_picker: ^1.0.0
     cached_network_image: ^3.3.0
     sentry_flutter: ^8.8.0
     intl: ^0.19.0
   dev_dependencies:
     build_runner: ^2.4.0
     riverpod_generator: ^2.3.0
     hive_generator: ^1.1.0
   ```
3. Place `google-services.json` and `GoogleService-Info.plist`.
4. Implement `AppConfig` with `--dart-define` values.
5. Implement `AuthService` (JWT store, refresh, `getToken()`).
6. Implement `auth_provider.dart` (Riverpod `StateNotifier`).
7. Implement `PhoneEntryScreen` and `OtpVerificationScreen`.
8. Wire Firebase OTP → Vercel exchange → store JWT → navigate to home.
9. Implement `graphql_client.dart` using stored JWT.
10. Implement `VercelApiService`.

**Verification:**
- App launches without crash
- Phone OTP flow completes
- JWT stored in `flutter_secure_storage`
- App restart restores session from storage
- Sign out clears storage and returns to phone entry screen

---

### Phase 4 — Tournament and Team Management (Organizer Flows)

**Goal:** Organizer can create tournaments, add teams, add players, generate fixtures.

**Steps:**
1. Implement `TournamentListScreen` — GraphQL query to Nhost.
2. Implement `CreateTournamentScreen` — POST to Vercel `/api/tournaments/create`.
3. Implement `TournamentDetailScreen` — tabs: fixtures, standings, teams.
4. Implement `TeamManagementScreen` — list teams, add team via Vercel.
5. Implement `AddPlayerScreen` — add player by phone via Vercel.
6. Implement team logo upload: `image_picker` → Nhost Storage → Vercel `update-logo`.
7. Implement fixture generation: Vercel `/api/fixtures/generate`.

**Verification:**
- Create tournament → appears in list
- Add teams → appear in tournament detail
- Add players by phone number → appear in team roster
- Generate fixtures → matches appear in fixture list
- Logo upload → logo appears in team card

---

### Phase 5 — Live Scoring (Score Admin Flow)

**Goal:** Score admin can enter live scores with offline support.

**Steps:**
1. Implement `QueuedScoreEntry` Hive type adapter. Run `build_runner`.
2. Implement `OfflineQueueService` (enqueue, flush, markSynced).
3. Implement `ConnectivityProvider` (Riverpod StreamProvider).
4. Wire reconnect event → flush queue.
5. Implement `ScoreEntryScreen`:
   - Shows current score
   - Sport-specific input fields (from `sport.score_schema`)
   - On save: enqueue → flush → show feedback
6. Implement `completeMatch` flow — Vercel `/api/matches/complete`.

**Verification:**
- Save score while online → appears in Hasura immediately
- Save score while offline (airplane mode) → queued locally
- Reconnect → queued scores flush in order
- Complete match → match status updates to `completed`
- Completing match triggers Trigger 2 → `points_table` updated

---

### Phase 6 — Real-time Subscriptions (Spectator Flow)

**Goal:** Spectators see live score and standings update instantly without refresh.

**Steps:**
1. Implement `liveScoreProvider` (Riverpod `StreamProvider.family`).
2. Implement `LiveScoreScreen` consuming `liveScoreProvider`.
3. Implement `liveStandingsProvider` (Riverpod `StreamProvider.family`).
4. Implement `StandingsScreen` consuming `liveStandingsProvider`.
5. Implement `matchStatusProvider` for fixture list live badge.
6. Verify provider disposal on screen exit (no memory leak).

**Verification:**
- Open LiveScoreScreen on Device A (spectator)
- Enter score on Device B (score admin)
- Device A screen updates within 3 seconds without any user action
- Complete match on Device B → standings update on Device A automatically
- Navigate away from LiveScoreScreen → WebSocket subscription cancelled

---

### Phase 7 — Push Notifications

**Goal:** Spectators receive FCM push on match result.

**Steps:**
1. Implement FCM token registration on app start.
2. On auth success: save FCM token to `devices` table (GraphQL mutation, direct to Nhost).
3. Implement foreground notification handler.
4. Implement background notification handler.
5. `send-notification` Vercel route is called from `complete-match` route (fire and forget).
6. Implement `NotificationsScreen` with `notificationsSubscription`.

**Verification:**
- Complete a match → FCM notification arrives on follower's device
- Notification appears in `NotificationsScreen`
- Marking notification read → `is_read` updates in DB

---

### Phase 8 — Polish and Production Hardening

**Goal:** App ready for production use.

**Steps:**
1. Enable Hasura Allow List — register all GraphQL operations.
2. Configure Sentry: `SentryFlutter.init`, wrap `OfflineQueueService.flush` calls.
3. Add `CachedNetworkImage` shimmer placeholders everywhere.
4. Add error states to all screens (network error, empty state).
5. Handle JWT refresh correctly on all 401 responses.
6. Test shadow user flow: add player by phone → player signs up → sees their history.
7. Set `--release` build with `--dart-define` production values.
8. Test on physical device on real 4G (not emulator).

**Verification:**
- App handles offline → online transition gracefully
- App handles 401 → silent JWT refresh → retry transparently
- Sentry receives a test error
- Release APK < 25MB
- All screens have correct empty and error states

---

*This document is the complete specification for PlayStats V2. An agent working from this document should be able to execute each phase independently, verify completion, and proceed to the next phase without human intervention except for Phase 0 (external service provisioning which requires browser access).*