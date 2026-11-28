# YEMTRIP

**YEMTRIP** is a smart tourism app for Yemen (Flutter, **web + Android**). It is Arabic first (RTL) with an
English toggle, light and dark themes.

Travelers can discover cities, landmarks, hotels and events, see them on a real map, save favorites, and
plan trips with **YEMAI**, an assistant made of 5 AI agents (Orchestrator, Destination Discovery,
Destination Expert, Trip Planner, Visit Preparation) running on Gemini. YEMAI builds a day-by-day plan,
checks the real weather forecast, reviews its own plan and shows how the agents worked.

The app **informs and plans only — no bookings, no payments and no prices.** Visitors can browse as a guest; chat, trip plans, favorites and reviews need an account.

- Backend: Supabase (Postgres with RLS, email auth, Edge Function `agents`).
- Agents design: [docs/agents.md](docs/agents.md). Photo / map / font credits: [CREDITS.md](CREDITS.md).

## Run locally

1. Install Flutter 3.50+ (Dart 3.14).
2. Create `.env` in the project root (it is git-ignored; see `.env.example`):

   ```
   SUPABASE_URL=https://<project-ref>.supabase.co
   SUPABASE_ANON_KEY=<anon / publishable key>
   ```

3. Run:

   ```
   flutter pub get
   flutter run -d chrome --dart-define-from-file=.env
   ```

   In VS Code just press F5 (`.vscode/launch.json` passes the same flag).

Checks:

```
flutter analyze
flutter test
```

`test/layout_matrix_test.dart` renders every screen at 360 px and tablet width, light/dark, Arabic/English
and with large text, and fails on any overflow. Add `--dart-define=SCREENSHOTS=true` to save PNGs to
`build/screens/`.

## For developers

New to the project? Read in this order: this README → the top of [CLAUDE.md](CLAUDE.md) (project rules +
"Start here") → [docs/agents.md](docs/agents.md) (YEMAI agents).

**Tools:** Flutter 3.50 (Dart 3.14), Node.js (for `npx supabase`, `npx deno`, `npx vercel`), PowerShell
(the scripts in `tool/` are `.ps1`). Docker is **not** needed: we work against the linked Supabase project.

**Where the code is:**

| What | Where |
|---|---|
| Screens | `lib/features/<screen>/` |
| Shared widgets | `lib/widgets/` |
| All UI texts (Arabic + English) | `lib/core/l10n/app_strings.dart` |
| App state (one `AppState`) | `lib/data/app_state.dart` |
| Server calls | `lib/data/backend.dart` (interface) + `supabase_backend.dart`; tests use `test/support/fake_backend.dart` |
| YEMAI agents (Edge Function) | `supabase/functions/` (see docs/agents.md) |
| Database | `supabase/migrations/` (schema, RLS) + `supabase/seed.sql` (content, source of truth) |

**All checks** (run before every commit; GitHub Actions runs the same on every push, see
`.github/workflows/ci.yml`):

```
flutter analyze
flutter test
npx deno check supabase/functions/agents/index.ts
npx deno test --allow-env supabase/functions/_shared/
```

**Deploy the agents function:** `npx supabase functions deploy agents --yes`. Secrets
(`npx supabase secrets set NAME=value`): `GEMINI_API_KEY` (required); optional `GEMINI_MODEL`,
`GEMINI_FALLBACK_MODEL`, `GEMINI_THINKING_LEVEL` (see docs/agents.md).

**Change the database:**

1. Add a new file `supabase/migrations/<YYYYMMDDHHMMSS>_<name>.sql`. Write it so it can run twice
   (`if not exists`, `create or replace`, `drop policy if exists`…), enable RLS on every new table and give
   explicit grants (default privileges are revoked).
2. Apply it: `npx supabase db query --remote --yes -f supabase/migrations/<file>.sql` (no DB password needed).
3. Content changes go in `supabase/seed.sql` (re-runnable): `npx supabase db query --remote --yes -f supabase/seed.sql`.

> **Note on the migration history:** on the live project only `20261120000000_core_schema` is recorded as
> applied; the later files were applied with `db query`, so they are not in the history. Do **not** run
> `npx supabase db push` on the live project until the history is repaired (it would try to run them again).
> For a brand-new empty project `db push --include-seed` is fine.

**Deploy the web app:** only with `tool/deploy_web.ps1` (see Deploy below). Never build the web app with
`.env` (it holds other tokens).

## Demo account

Demo account credentials are shared privately with the instructor.

Already confirmed, so it can log in even while email confirmation is on. YEMAI needs a signed-in user and
allows **20 requests per hour per user**.

## Deploy

### Web — live at <https://yemtrip.vercel.app> (Vercel, static)

Code: <https://github.com/MouathAlAmoudi/yemtrip> (private).

1. Create `.env.web` (git-ignored) with **only** `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Never put
   `FIGMA_TOKEN` or any other secret in it — everything in this file is compiled into the public JS.
2. Once per PC: `npx vercel login`, then `npx vercel link --yes --project yemtrip` (writes the git-ignored
   `.vercel/project.json`).
3. Build and publish to production (same URL every time):

   ```
   powershell -ExecutionPolicy Bypass -File tool/deploy_web.ps1
   ```

   It runs `tool/build_web.ps1` (checks `.env.web`, runs
   `flutter build web --release --dart-define-from-file=.env.web`, then scans `build/web` for every other
   value in `.env` and stops if one is found), then uploads only `build/web` with
   `npx vercel deploy build/web --prod`. To build without deploying, run `tool/build_web.ps1` alone.

Page refresh works on any route: the app uses hash URLs (`/#/place/shibam`), and `web/vercel.json`
(copied into `build/web`) sends every other path to `index.html`.

Supabase → Authentication → URL Configuration:

- **Site URL:** `https://yemtrip.vercel.app`
- **Redirect URLs:** `https://yemtrip.vercel.app/**` and, for local runs, `http://localhost:*/**`

### Android (APK)

Package: `com.yemtrip.app`, app name **YEMTRIP**. Needs the Android SDK and JDK 17 (Android Studio installs
both). Then:

```
flutter build apk --release --dart-define-from-file=.env.web
```

The release build is still signed with the debug key; add a real keystore (`android/key.properties`,
git-ignored) before publishing to Google Play.

### Supabase (backend)

```
npx supabase link --project-ref <project-ref>
npx supabase db push --remote --include-seed     # NEW empty project only: schema + content (needs the DB password)
npx supabase secrets set GEMINI_API_KEY=...       # Gemini key for the agents
npx supabase functions deploy agents --yes
```

On the existing project, apply changes with `db query` (see "For developers" above).

Without the DB password a single SQL file can be applied with
`npx supabase db query --remote --yes -f <file.sql>`.

## Security

- `.env`, `.env.web`, keystores and `supabase/.temp` are git-ignored. The anon key is public by design;
  the data is protected by Row Level Security:
  content tables (`cities`, `landmarks`, `hotels`, `events`) are read-only for everyone; `profiles`,
  `favorites`, `trips`, `chat_messages` are owner-only; `agent_requests` (the hourly limit) is not
  reachable from the API at all.
- The `agents` function refuses requests without a signed-in user (401) and above 20 requests per hour
  (429, with a clear Arabic message in the app). The Gemini key lives only in Supabase secrets.
