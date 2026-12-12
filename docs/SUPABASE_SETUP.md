# Supabase Setup Runbook (Phase 8)

This runbook provisions the Supabase project that backs the notification inbox
(Realtime) and push dispatch. All values below are placeholders. Never commit
real keys, JWT secrets or service-account files.

## Prerequisites

- Supabase CLI installed (`supabase --version`).
- Authenticate with `supabase login`, or in a non-TTY shell export
  `SUPABASE_ACCESS_TOKEN=<personal-access-token>` first.
- A Supabase account with permission to create a project.

## 1. Create the project and link it

1. Create a project in the Supabase dashboard. Note the project ref
   (`<project-ref>`), the project URL and the anon key.
2. From the repository root:

```
supabase link --project-ref <project-ref>
```

## 2. Apply the schema

```
supabase db push
```

This applies `supabase/migrations/0001_notifications.sql` (tables, RLS,
Realtime publication) and `supabase/migrations/0002_notifications_read_at_only.sql`
(column-level grant: clients may update only `notifications.read_at`).

Verify in the dashboard:

- Tables `notifications`, `push_devices`, `notification_preferences` exist with
  RLS enabled.
- Database > Publications > `supabase_realtime` contains `notifications`.

## 3. Deploy the Edge Function

```
supabase functions deploy send-push
```

## 4. Function secrets

`send-push` reads these variables (see `supabase/functions/send-push/index.ts`):

```
supabase secrets set WEBHOOK_SECRET=<random-shared-secret>
supabase secrets set FCM_PROJECT_ID=<firebase-project-id>
supabase secrets set FCM_ACCESS_TOKEN=<short-lived-oauth-access-token>
```

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected automatically by
Supabase into Edge Functions. The service-role key must never ship in the app.
The app only ever holds the anon key.

Live FCM delivery is deferred (decision D-01). APNs delivery is not
implemented in the function yet; iOS is deferred (D-03). The secrets are
documented so the function can be exercised once Firebase is configured.

## 5. Database webhook

Dashboard > Database > Webhooks > Create:

- Table: `public.notifications`, event: INSERT.
- Type: Supabase Edge Function, function `send-push`, method POST.
- Header `x-webhook-secret: <same value as WEBHOOK_SECRET>`.

## 6. Share the JWT secret with FastAPI

The app fetches a Realtime token from `POST /api/v1/auth/realtime-token`.
FastAPI must sign it with the Supabase project JWT secret (Project Settings >
API > JWT Secret) using HS256, with claims:

- `sub`: the user id as text (RLS compares `auth.jwt()->>'sub'` to `user_id`).
- `role`: `authenticated`.
- `aud`: `authenticated`.
- `exp`: short lifetime (for example 1 hour).

## 7. App configuration

Pass these dart-defines (names from `BackendConfig`):

```
flutter run -d <device-id> \
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon-key> \
  --dart-define=API_BASE_URL=https://<your-fastapi-host> \
  --dart-define=USE_MOCK=false
```

## 8. Verification (manual insert)

In the SQL editor (runs as service role), insert a row for the signed-in user:

```
insert into public.notifications (user_id, type, title, body, entity_id)
values ('<user-id>', 'whale', 'Whale move', 'Test whale alert', 'test-1');
```

Expected with the app open: a banner within about 1 second, the Alerts badge
increments and the row appears in the inbox.

Troubleshooting checklist (RESEARCH Pitfall 2):

1. `supabase_realtime` publication includes `notifications`.
2. JWT `sub` equals the row `user_id` (text, exact match).
3. The client calls `setAuth(<realtime-jwt>)` before subscribing.
4. The select RLS policy `notifications_select_own` exists.
5. JWT claims `role` and `aud` are `authenticated`; the token is not expired.

## 9. Mock mode simulation and adb cold start

- Build with `--dart-define=USE_MOCK=true` and open `/debug/notifications` to
  simulate foreground, background-tap and missing-alert cases.
- Cold-start deep link on Android (app force-stopped first):

```
adb shell am force-stop com.quantachain.mobile
adb shell am start -W -a android.intent.action.VIEW -d "quantachain://alerts/alert-critical-demo"
```

## 10. Deferred

- Live FCM push delivery and `google-services.json` (D-01).
- iOS device verification and APNs (D-03).
