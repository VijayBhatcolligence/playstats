# Phase 0 Checklist — PlayStats V2

Complete these steps before moving to Phase 1 (Database Schema).

---

## Already Done

- [x] Firebase project created (playstats-d5782)
- [x] google-services.json downloaded (in `docs/`)
- [x] GoogleService-Info.plist downloaded (in `docs/`)
- [x] Firebase service account JSON downloaded (in `docs/`)
- [x] Project folder structure created
- [x] `.gitignore` created
- [x] `.env.example` created
- [x] `database/schema.sql` created (complete SQL with all 12 tables, triggers, indexes, seed data)
- [x] `database/hasura-permissions.md` created (step-by-step Hasura permission guide)
- [x] `database/seed.sql` created (sports table inserts)
- [x] `vercel-api/` structure created with package.json, tsconfig.json, vercel.json

---

## Still Needed — Nhost

- [ ] Create Nhost project at https://app.nhost.io
- [ ] Note `NHOST_SUBDOMAIN` from dashboard
- [ ] Note `NHOST_REGION` from dashboard
- [ ] Go to Hasura Console → Settings → Env Vars
- [ ] Set `HASURA_GRAPHQL_JWT_SECRET` to: `{ "type": "HS256", "key": "<NHOST_JWT_SECRET>" }`
- [ ] Set `HASURA_GRAPHQL_UNAUTHORIZED_ROLE` to: `public`
- [ ] Verify Hasura Console is accessible at `https://<subdomain>.hasura.<region>.nhost.run/console`

---

## Still Needed — Firebase

- [ ] Enable Phone Authentication in Firebase Console → Authentication → Sign-in method
- [ ] Enable Cloud Messaging (FCM) in Firebase Console → Cloud Messaging
- [ ] Get FCM Server Key from Firebase Console → Project Settings → Cloud Messaging

---

## Still Needed — Generate Secrets

- [ ] Generate `NHOST_JWT_SECRET`: run `openssl rand -hex 32`
- [ ] Generate `INTERNAL_API_SECRET`: run `openssl rand -hex 32`

---

## Still Needed — Environment File

- [ ] Copy `.env.example` to `.env`
- [ ] Fill in `NHOST_SUBDOMAIN` (from Nhost dashboard)
- [ ] Fill in `NHOST_REGION` (from Nhost dashboard)
- [ ] Fill in `NHOST_ADMIN_SECRET` (from Nhost dashboard)
- [ ] Fill in `NHOST_JWT_SECRET` (the one you generated above)
- [ ] Fill in `NHOST_HASURA_ENDPOINT` → `https://<subdomain>.hasura.<region>.nhost.run/v1/graphql`
- [ ] Fill in `NHOST_BACKEND_URL` → `https://<subdomain>.nhost.run`
- [ ] Fill in `FIREBASE_SERVICE_ACCOUNT` (paste entire JSON as single-line string)
- [ ] Fill in `FIREBASE_FCM_SERVER_KEY` (from Firebase console)
- [ ] Fill in `INTERNAL_API_SECRET` (the one you generated above)

---

## Verification — Phase 0 Complete When:

1. Nhost dashboard shows project running
2. Hasura Console is accessible and shows no tables yet (schema comes in Phase 1)
3. Firebase Console shows Phone Auth enabled
4. `.env` file exists with all values filled in
5. `.env` is NOT committed to git (check with `git status`)

---

## Next Step

Proceed to **Phase 1 — Database Schema**: run `database/schema.sql` in Hasura Console SQL tab.
