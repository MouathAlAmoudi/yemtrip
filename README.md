# YEMTRIP

**YEMTRIP** is a smart tourism app for Yemen (Flutter, **web + Android**). It is Arabic first (RTL) with an
English toggle, light and dark themes.

Travelers can discover cities, landmarks, hotels and events, see them on a real map, save favorites, and
plan trips with **YEMAI**, an assistant made of 5 AI agents (Orchestrator, Destination Discovery,
Destination Expert, Trip Planner, Visit Preparation) running on Gemini. YEMAI builds a day-by-day plan,
checks the real weather forecast, reviews its own plan and shows how the agents worked.

The app **informs and plans only — no bookings and no payments.** Prices are shown as information.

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

## Demo account

| Email | Password |
|---|---|
| `demo@yemtrip.test` | `YemTrip-Demo-2026` |

Already confirmed, so it can log in even while email confirmation is on. YEMAI needs a signed-in user and
allows **20 requests per hour per user**.

## Deploy

### Web (static hosting, e.g. Netlify drag-and-drop)

1. Create `.env.web` (git-ignored) with **only** `SUPABASE_URL` and `SUPABASE_ANON_KEY`. Never put
   `FIGMA_TOKEN` or any other secret in it — everything in this file is compiled into the public JS.
2. Build:

   ```
   powershell -ExecutionPolicy Bypass -File tool/build_web.ps1
   ```

   The script checks `.env.web`, runs `flutter build web --release --dart-define-from-file=.env.web`, and
   then scans `build/web` for every other value in `.env` (it stops if one is found).
3. Drag the `build/web` folder onto <https://app.netlify.com/drop>.

Page refresh works on any route: the app uses hash URLs (`/#/place/shibam`), and `web/_redirects`
(copied into `build/web`) sends every path to `index.html` for direct links.

After the first deploy, in Supabase → Authentication → URL Configuration, set **Site URL** to the Netlify
address so the sign-up confirmation email links back to the app.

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
npx supabase db push --remote --include-seed     # schema + content (needs the DB password)
npx supabase secrets set GEMINI_API_KEY=...       # Gemini key for the agents
npx supabase functions deploy agents
```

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
