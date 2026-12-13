# MOVA — Architecture

Status: MVP under construction. This document records the decisions that the code already follows,
so new modules stay consistent.

## Shape

Modular monolith: one deployable Spring Boot service with one package per bounded context. Modules
never reach into each other's repositories; they collaborate through published services and domain
events, which keeps a future split into services mechanical instead of archaeological.

```
apps/mova_app ──HTTP/JSON──▶ services/mova-api ──JDBC──▶ PostgreSQL
                                   │
                                   ├── (later) AI gateway ──▶ multimodal model
                                   ├── (later) media storage (S3-compatible)
                                   └── (later) FCM push
```

## Bounded contexts

| Context | Responsibility | MVP |
| --- | --- | --- |
| identity | accounts, credentials, sessions, refresh-token family | yes |
| profile | goals, experience, training location, visibility | yes |
| nutrition | food catalogue, servings, diary, water, targets | catalogue + diary |
| training | exercise library, plans, sessions, sets | library, plans, session log |
| activity | GPS sessions, splits, route | next |
| ai | photo/text analysis, resolver, corrections | next |
| social | follow graph, feed, kudos, comments | later |
| challenges | challenges, leaderboards | later |
| gamification | points, streaks, badges | later |
| progress | weight, measurements, photos, trends | later |
| billing | plans, entitlements, mobile money | later |
| notifications | push, email, in-app | later |
| media | uploads, variants, signed URLs | later |
| admin | moderation, catalogue curation | later |

## Decisions worth remembering

| Decision | Why | Rejected alternative |
| --- | --- | --- |
| Modular monolith for the MVP | One deploy, one database, fastest path to a working product; module boundaries already enforced in code | Microservices (operational cost with no users yet) |
| JWT access (15 min) + rotating refresh stored as SHA-256 hash | Stateless reads, revocable sessions, reuse detection | Server sessions (extra round trip per request), long-lived JWT (no revocation) |
| Refresh reuse revokes the whole family | Stolen refresh tokens cannot silently keep a session alive | Ignoring reuse (undetected theft) |
| UUIDv7 generated in the application | Time-ordered keys, no DB round trip, portable across stores | `serial`/identity (guessable, migration pain) |
| Schema owned by Flyway, Hibernate in `validate` | One source of truth, safe deploys | `ddl-auto: update` (drifts silently) |
| No PostgreSQL extensions | Works on managed Postgres (RDS, Cloud SQL, Supabase) and on Windows dev boxes where C extensions may not load | `unaccent`/`pg_trgm` now; add a trigram index later behind an opt-in migration |
| Accent folding in the application (`Text.normalize`) | Deterministic between Java and SQL, testable, no extension dependency | `unaccent()` in queries |
| Composition per 100 g + household servings | "1 concha de funge" is how people actually eat; grams are a conversion, not the input | Grams-only logging |
| Seed foods carry `verified = false` and a confidence value | Editorial honesty: nutritionist sign-off is a workflow, not a commit | Treating curated data as authoritative |

## Nutrition + AI contract

The model never invents macros.

1. The vision/text model receives the user's input plus a shortlist of catalogue candidates and
   returns **food ids + portion guesses + confidence**, not nutrition numbers.
2. A deterministic resolver maps ids + portions → grams → macros from `food_items`/`food_servings`.
3. Any dish without a catalogue match becomes a *proposed* food item (status `AI_DERIVED`,
   `verified = false`) that the user confirms before it enters their diary.
4. `meal_log_items` stores `kcal`, `kcal_min`, `kcal_max` and `confidence`, so the UI can show a range
   instead of false precision; user corrections flip `user_corrected` and feed the evaluation set.
5. Guardrails: never suggest a calorie deficit below the configured floor, never present medical
   advice, always show the uncertainty.

## Diary semantics

- One day = `[00:00, 24:00)` in `Africa/Luanda`, not the server timezone: the user's day is the unit
  the UI shows, and Luanda is UTC+1 year-round (no DST to model).
- Macros are computed when the meal is written and stored on `meal_log_items`, so editing the
  catalogue later never rewrites history; totals are just a sum over the day's rows.
- Writes carry a client-generated `clientId`; a replay returns the row that already exists instead of
  appending a duplicate. The mobile queue can therefore retry blindly after a timeout. The unique
  index is the arbiter, so two replays arriving at the same instant cannot both insert: the loser
  reads back the winner's row and answers with it instead of failing.
- An entry belongs to the day of its stored timestamp, never to the clock at read time: water queued
  before midnight and delivered after it is still counted on yesterday and the response says so.
- A catalogue `foodId` is authoritative; free text is a fallback that must bring its own `kcal`,
  otherwise the request is rejected (`item_needs_kcal`) rather than inventing a number. Free-text
  numbers are bounds-checked (no negative macros, `confidence` in 0..1) and the estimate must sit
  inside the range it declares (`invalid_kcal_range`).
- Targets are versioned by `effective_from`: setting a target upserts today's row, and reading returns
  the row in force, so historical days keep the target they were lived under.

## Training semantics

- A session is a workout that actually happened: `workout_sessions` (one per user per `clientId`) with
  ordered `workout_sets` frozen at write time (reps, weight, RPE). Sets reference the catalogue by id;
  an unknown exercise fails the whole write (`exercise_not_found`) rather than storing an orphan.
- The idempotency rule is the diary's: `clientId` is unique per user, a replay answers with the stored
  session, and two simultaneous replays cannot both insert — the loser reads back the winner's row.
- `setIndex` comes from the list order on the server, so the client never sends a second numbering that
  could disagree. Volume = Σ reps × kg, rounded to one decimal once, on the server; the client overlay
  reuses the same rule so the number does not jump after a sync.
- The day endpoint aggregates `[00:00, 24:00)` `Africa/Luanda` from `startedAt`: a session finished in
  the gym basement and delivered the next morning still belongs to the day it was performed.
- Plans are a rotation of days, each with ordered exercises (sets, rep range, rest — no load: weight
  is earned in the session). MOVA templates are rows with `owner_id` null and `is_template` true;
  adopting one writes a private copy owned by the user, so editorial changes never rewrite what
  somebody is training. A retried adopt is idempotent on the template title and returns the copy
  that already exists.
- The rotation is driven by the workout log, not the calendar: `nextDayIndex` is how many sessions
  the user logged since adoption modulo the number of days, so three workouts in a weekend advance
  three days and a skipped week advances none.
- `planDayId` on a session is metadata: a stale or unknown reference is dropped (`null` in the view)
  rather than rejecting the write, because the offline queue may deliver a session whose plan was
  replaced — losing the whole workout would be worse than losing the link to the day.

## Client

- Flutter, feature-first: `features/<context>/{data,presentation}`; shared pieces in `core/` and
  `design_system/`.
- Riverpod for state; `SessionController` is the single source of truth for "am I signed in", and the
  router redirect is derived from it.
- Dio interceptor adds the bearer token and refreshes once per burst of 401s (single-flight),
  because parallel refreshes would revoke each other.
- Offline-first, three layers under `core/offline/`:
  - `LocalStore` abstracts persistence (`shared_preferences` wired in `main.dart`; `MemoryStore` is
    the default, so widget tests never touch platform channels).
  - `JsonCache` keeps the last successful response per user per name (`day:<ISO>`, `food:<id>`,
    `catalogue::<page>`, `plan:active`, `plans`, `me`) with a 12 h freshness hint. While offline, a
    hit renders the screen and a miss surfaces the normal error. The user id is part of every key, so
    caches cannot leak between accounts; logout flushes the queue, then clears that user's cache.
  - `Outbox` is a durable per-user FIFO of `PendingWrite` (method, path, body, createdAt). Writes
    are queued with the same `clientId` the server dedupes on, and `loggedAt` is frozen at queue
    time so a replay hours later still lands on the day the user ate.
- `OutboxRunner` replays in order: success removes the write, a network failure stops the run (the
  rest stay queued), a permanent 4xx drops it — except 401/408/429, which are retried.
- `SyncController` owns the network story for the UI (`SyncState`: online, pending, flushing). It
  retries on a 45 s timer (with a 3-minute cooldown while offline, since a failed attempt already
  costs the full connect timeout), on the next successful read (`connectionRestored()`) or from the
  banner button. `SyncBanner` in the shell only takes space when something is queued or offline.
- Writes made offline come back as `local:<clientId>` ids; the day view overlays queued meals and
  water on the cached day (`pending_overlay.dart`), resolving each `foodId` from the cached
  catalogue and labelling a never-cached food "Alimento por sincronizar" instead of inventing
  kcal. Deleting a `local:` meal simply removes its queued write.
- Workouts follow the same pattern: `TrainingApi.logSession` queues with `startedAt` frozen, and
  `session_overlay.dart` merges the queued sessions into the cached day. The "Hoje" card marks them
  "por sincronizar" until the queue drains, so finishing a workout offline never reads as "sem treino
  hoje".
- Catalogue and training reads fall back to cached pages when the network is gone, and offline
  search filters the cached bootstrap page by name (and muscle group) — data-light by design.

## Security and privacy

- Passwords: BCrypt cost 12. Login failures do not reveal whether the email exists.
- Access token claims: `sub`, `email`, `rgn` (market), `scope` (plan entitlements), `iss`, `exp`.
- Health data is private by default (`user_profiles.visibility = PRIVATE`); consent records are
  modelled separately so the legal text can evolve without touching the profile.
- Angola: Lei 22/11 (data protection) — export/delete flows are a product requirement, not an add-on.
  `GET /api/v1/me/export` returns every record the caller owns (account, profile, targets, meals,
  water) as a downloadable JSON, never the password hash. `DELETE /api/v1/me` re-authenticates with
  the password and removes rows leaf-up explicitly: refresh tokens, meal items, meals, water, targets,
  profile, user. `privacy` is the only module allowed to reach into other modules' repositories.
- Errors never leak stack traces: one envelope (`code`, `message`, `fieldErrors`, `path`).
- An unmapped path is a client mistake: 404 `not_found` (handled both as
  `NoHandlerFoundException` and Spring 6.1's `NoResourceFoundException`), never a 500.

## Environments

- Profiles: `dev` is the default (`application.yml`, development JWT secret, Swagger on, SQL logs
  visible); `prod` (`application-prod.yml`) has no default for `MOVA_DB_URL`, `MOVA_DB_USER`,
  `MOVA_DB_PASSWORD` or `MOVA_JWT_SECRET`, so a missing value stops the boot instead of silently
  falling back. The development secret is rejected under `prod`.
- In `prod`: springdoc and Swagger UI are off, health details are hidden, error messages and
  stack traces are suppressed in the response, root logging is `WARN`, and
  `server.forward-headers-strategy=framework` honours the terminating proxy.
- CORS is an explicit allow-list (`mova.cors.allowed-origins`, empty by default because mobile
  clients send no `Origin`); no wildcard, no credentials, `Content-Disposition` exposed so the
  export filename reaches a browser client.
- `infra/docker-compose.yml` takes the database password from `MOVA_DB_PASSWORD` (compose fails
  fast when unset; copy `infra/.env.example` to `infra/.env`) and keeps Redis behind the `cache`
  profile, since nothing needs it yet.

## Roadmap

1. **Now** — auth, profile, catalogue search, diary (meals, water, targets), app shell (done).
2. **Plans** — deterministic plan generator from profile + catalogue/equipment constraints.
3. **Activity** — GPS capture, server sessions, splits; Health Connect / Google Fit later.
4. **MOVA AI** — photo analysis behind a flag, resolver, correction loop, golden set.
5. **Social + gamification** — follow, feed, challenges, streaks.
6. **Billing** — freemium entitlements, mobile money (Multicaixa Express, Unitel Money), stores.
