# Hasura Permissions — Step-by-Step Setup Guide

## Prerequisites

- Hasura Console is accessible at `https://<subdomain>.hasura.<region>.nhost.run/console`
- All 12 tables have been created (run `schema.sql` first)

---

## Step 1: Configure JWT in Hasura

1. Open Hasura Console
2. Go to **Settings** (gear icon) or **Env Vars**
3. Set **HASURA_GRAPHQL_JWT_SECRET** to:

```json
{
  "type": "HS256",
  "key": "<YOUR_NHOST_JWT_SECRET>"
}
```

Replace `<YOUR_NHOST_JWT_SECRET>` with the exact same value used in Vercel env vars.

4. Set **HASURA_GRAPHQL_UNAUTHORIZED_ROLE** to: `public`

This allows unauthenticated requests to use the `public` role automatically.

---

## Step 2: Set Permissions for `public` Role

For each table below, go to **Data** → click the table → **Permissions** tab → add a row for role `public`.

### sports
- **SELECT**: Allow, no filter (`{}` = all rows), all columns
- INSERT / UPDATE / DELETE: No access

### tournaments
- **SELECT**: Allow, filter: `{"is_public": {"_eq": true}}`, all columns
- INSERT / UPDATE / DELETE: No access

### teams
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### matches
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### match_scores
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### players
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### points_table
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### users
- No access (all operations blocked)

### notifications
- No access (all operations blocked)

### devices
- No access (all operations blocked)

### user_tournament_follows
- No access (all operations blocked)

### tournament_admins
- No access (all operations blocked)

---

## Step 3: Set Permissions for `user` Role

For each table below, go to **Permissions** tab → add a row for role `user`.

The JWT contains `x-hasura-user-id` in the claims. Use `X-Hasura-User-Id` in filter expressions.

### sports
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access

### tournaments
- **SELECT**: Allow, filter:
  ```json
  {
    "_or": [
      {"is_public": {"_eq": true}},
      {"created_by": {"_eq": "X-Hasura-User-Id"}}
    ]
  }
  ```
  All columns.
- **INSERT**: Allow, columns: `name, sport_id, format, is_public, start_date, end_date, metadata`
  - Column preset: `created_by` = `X-Hasura-User-Id`
- **UPDATE**: Allow, filter: `{"created_by": {"_eq": "X-Hasura-User-Id"}}`
  - Columns: `name, is_public, status, start_date, end_date, metadata`
- **DELETE**: No access

### teams
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access (all writes go through Vercel with admin secret)

### matches
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access (all writes go through Vercel with admin secret)

### match_scores
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access (all writes go through Vercel with admin secret)

### players
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access (all writes go through Vercel with admin secret)

### points_table
- **SELECT**: Allow, no filter (`{}`), all columns
- INSERT / UPDATE / DELETE: No access (written by Trigger 2 only)

### users
- **SELECT**: Allow, filter: `{"id": {"_eq": "X-Hasura-User-Id"}}`, all columns
- INSERT: No access (created by Vercel auth exchange)
- **UPDATE**: Allow, filter: `{"id": {"_eq": "X-Hasura-User-Id"}}`
  - Columns: `name, handle, avatar_url`
- DELETE: No access

### notifications
- **SELECT**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`, all columns
- INSERT: No access (created by Vercel notifications route)
- **UPDATE**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`
  - Columns: `is_read`
- DELETE: No access

### devices
- **SELECT**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`, all columns
- **INSERT**: Allow, columns: `fcm_token, platform`
  - Column preset: `user_id` = `X-Hasura-User-Id`
- **UPDATE**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`
  - Columns: `fcm_token, platform`
- **DELETE**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`

### user_tournament_follows
- **SELECT**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`, all columns
- **INSERT**: Allow, columns: `tournament_id`
  - Column preset: `user_id` = `X-Hasura-User-Id`
- UPDATE: No access
- **DELETE**: Allow, filter: `{"user_id": {"_eq": "X-Hasura-User-Id"}}`

### tournament_admins
- **SELECT**: Allow, filter:
  ```json
  {
    "tournament": {
      "created_by": {"_eq": "X-Hasura-User-Id"}
    }
  }
  ```
  All columns. (User can see admins only for tournaments they own.)
- INSERT / UPDATE / DELETE: No access (managed through Vercel)

---

## Step 4: Enable Subscriptions

In Hasura Console, ensure WebSocket subscriptions are enabled (they are by default on Nhost).

Key subscription tables:
- `match_scores` — live scoring
- `points_table` — live standings
- `matches` — match status changes
- `notifications` — user notifications

Both `public` and `user` roles should be able to subscribe to tables they have SELECT access on.

---

## Step 5: Track Relationships (if not auto-tracked)

Hasura should auto-detect foreign keys. Verify these relationships exist:

- `tournaments.sport_id` → `sports.id` (object relationship: `sport`)
- `tournaments.created_by` → `users.id` (object relationship: `creator`)
- `teams.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `teams.captain_user_id` → `users.id` (object relationship: `captain`)
- `players.team_id` → `teams.id` (object relationship: `team`)
- `players.user_id` → `users.id` (object relationship: `user`)
- `matches.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `matches.team_a_id` → `teams.id` (object relationship: `team_a`)
- `matches.team_b_id` → `teams.id` (object relationship: `team_b`)
- `matches.winner_team_id` → `teams.id` (object relationship: `winner`)
- `match_scores.match_id` → `matches.id` (object relationship: `match`)
- `points_table.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `points_table.team_id` → `teams.id` (object relationship: `team`)
- `notifications.user_id` → `users.id` (object relationship: `user`)
- `notifications.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `devices.user_id` → `users.id` (object relationship: `user`)
- `user_tournament_follows.user_id` → `users.id` (object relationship: `user`)
- `user_tournament_follows.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `tournament_admins.tournament_id` → `tournaments.id` (object relationship: `tournament`)
- `tournament_admins.user_id` → `users.id` (object relationship: `user`)

Also verify array relationships (reverse):
- `tournaments` has array relationship `teams`, `matches`, `tournament_admins`, `points_table`, etc.
- `teams` has array relationship `players`
- `matches` has array relationship `match_scores`

---

## Step 6: Production — Enable Allow List

Before going to production, enable the Hasura Allow List. Register every GraphQL operation the Flutter app uses. This blocks arbitrary query injection from compromised clients.
