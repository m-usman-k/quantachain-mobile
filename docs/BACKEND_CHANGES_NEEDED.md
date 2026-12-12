# Backend Changes Needed

> Items the Flutter client cannot fix on its own. No backend repository was
> modified while producing this list.

## 1. Mobile OAuth redirect URI

The website starts OAuth with `GET /auth/oauth/{provider}/start` and completes it
at the **web** callback (`/auth/oauth/{provider}/callback?code=&state=`). A
mobile app needs its own redirect URI.

Required:

1. Allow `com.quantachain.app://oauth/google` and
   `com.quantachain.app://oauth/github` as extra redirect URIs in the backend
   OAuth settings (and register them in the Google Cloud Console and the GitHub
   OAuth app).
2. Return the same `AuthResponse` from the callback so the app can call
   `POST /auth/mfa/verify` when `mfa_required` is true.
3. Until then the app opens the authorization URL in the browser and tells the
   user that mobile sign-in is not configured; email/password sign-in is
   unaffected.

## 2. Background push notifications

The website only has the in-app notification inbox. Background push needs
backend support that does not exist yet:

- A device-registration endpoint (e.g. `POST /auth/push-devices { platform,
  fcm_token, app_version }` and `DELETE /auth/push-devices/{token}`), stored
  server-side.
- Sending FCM (Android) / APNs-through-FCM (iOS) when a `notifications` row is
  created, respecting the user's `preferences.notifications`.
- `BackendConfig.enableRemotePush` is `false` until this exists. The app's
  inbox (`/notifications`) works without it.

## 3. Research chart metric name

The website requests `GET /research/charts/{symbol}?metrics=price,sentiment,whale`
but the live backend rejects `whale`:

> Unknown metrics ['whale']; choose from ['price', 'volume', 'sentiment',
> 'netflow', 'predictions', 'whale_volume']

The app requests `price,sentiment,whale_volume` instead. Either rename the
metric in the backend (accept `whale`) or update the website to the supported
name.

## 4. WebSocket documentation

`/ws/onchain` (and the website's other realtime channels) are not in the
OpenAPI spec. The app implements `/ws/onchain?token=` with 1 s→15 s backoff and
status `connecting / live / degraded / disconnected`, but frame shapes are
unverified. Please document the frame schema and auth requirements.

## 5. Account deletion request body

`DELETE /auth/me` from the website sends no body, while the live server has
returned `401 Invalid password. Password confirmation is required to delete
account.` for an empty body. Decide the contract: either allow deletion with a
valid bearer token only, or require `{ password, confirm }` and update the
website. The app currently sends no body (matching the website).
