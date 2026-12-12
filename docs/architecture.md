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
| training | exercise library, plans, sessions, sets | library yes, plans next |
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
  appending a duplicate. The mobile queue can therefore retry blindly after a timeout.
- A catalogue `foodId` is authoritative; free text is a fallback that must bring its own `kcal`,
  otherwise the request is rejected (`item_needs_kcal`) rather than inventing a number.
- Targets are versioned by `effective_from`: setting a target upserts today's row, and reading returns
  the row in force, so historical days keep the target they were lived under.

## Client

- Flutter, feature-first: `features/<context>/{data,presentation}`; shared pieces in `core/` and
  `design_system/`.
- Riverpod for state; `SessionController` is the single source of truth for "am I signed in", and the
  router redirect is derived from it.
- Dio interceptor adds the bearer token and refreshes once per burst of 401s (single-flight),
  because parallel refreshes would revoke each other.
- Offline-first stance: catalogue reads are cacheable and idempotent writes carry a `client_id`
  (already enforced by unique indexes on `meal_logs` and `workout_sessions`).
- The nutrition screen still renders from the seeded catalogue; wiring it to `/nutrition/day` is the
  next client step (the API side is done).

## Security and privacy

- Passwords: BCrypt cost 12. Login failures do not reveal whether the email exists.
- Access token claims: `sub`, `email`, `rgn` (market), `scope` (plan entitlements), `iss`, `exp`.
- Health data is private by default (`user_profiles.visibility = PRIVATE`); consent records are
  modelled separately so the legal text can evolve without touching the profile.
- Angola: Lei 22/11 (data protection) — export/delete flows are a product requirement, not an add-on.
- Errors never leak stack traces: one envelope (`code`, `message`, `fieldErrors`, `path`).

## Roadmap

1. **Now** — auth, profile, catalogue search, diary (meals, water, targets), app shell (done).
2. **Plans** — deterministic plan generator from profile + catalogue/equipment constraints.
3. **Activity** — GPS capture, server sessions, splits; Health Connect / Google Fit later.
4. **MOVA AI** — photo analysis behind a flag, resolver, correction loop, golden set.
5. **Social + gamification** — follow, feed, challenges, streaks.
6. **Billing** — freemium entitlements, mobile money (Multicaixa Express, Unitel Money), stores.
