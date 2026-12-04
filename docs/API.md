# TAGGIT backend contract

The app talks to **your own API**, implemented in [`backend/`](../backend/README.md)
(Node.js, TypeScript, PostgreSQL). The exact contract is
[`docs/api/openapi.yaml`](api/openapi.yaml) (OpenAPI 3.1: paste it into
<https://editor.swagger.io> or import it into Postman to browse it). This page
covers what a schema can't: how the flows behave and the security rules the
server must follow.

## Connecting the app

| Setting | Where | Value |
|---|---|---|
| Base URL, version included | `API_BASE_URL` in `config/env.staging.json` / `env.prod.json` | `https://taggit.1x0f8pnm9r9ny.ap-south-1.cs.amazonlightsail.com/v1` (AWS Lightsail) |
| Mock vs real | `USE_MOCK_API` | `false` to call the API. `env.dev.json` keeps `true` so the app runs without a server. |

Every path in the app is in `lib/core/network/api_endpoints.dart`.
Staging and production must use **HTTPS**; only debug builds allow plain HTTP.

To run against the backend on your PC: start it (`backend/README.md`), then
use the **Taggit local API** run configuration (`config/env.local.json`,
`http://10.0.2.2:8080/v1`, which is how the Android emulator reaches your PC).
A real phone needs your PC's LAN address instead.

## Sign-in flow

```
App                                   API                              Email provider
 │ POST /auth/otp/request {email}  ──► │ create code, store its hash ──► │ "Your TAGGIT code: 482913"
 │ ◄── 202                             │                                 │
 │ POST /auth/otp/verify {email,code}► │ check hash, attempts, expiry
 │ ◄── 200 {accessToken, refreshToken, user}
 │ GET /devices  (Bearer access)    ──► │
 │ ◄── 401 (access token expired)      │
 │ POST /auth/token/refresh {refresh}► │ rotate: old refresh token is now spent
 │ ◄── 200 {accessToken, refreshToken} │
 │ GET /devices  (replayed)         ──► │
```

The app stores both tokens in the Keychain / Android Keystore, refreshes
automatically on 401 (one refresh at a time, then replays the waiting
requests), and signs the user out only if the refresh itself is rejected.
Offline is not a sign-out: if the refresh can't reach the server, the user
stays signed in.

### Email code rules (must-haves)

1. **6 digits from a cryptographically secure random generator.**
2. **Store only a hash** of the code (HMAC-SHA-256 with a server secret), never
   the code itself. Compare in constant time.
3. **Expires after 10 minutes**, is **single use**, and a new request
   **replaces** the previous code for that email.
4. **Five wrong attempts** void the code: answer `429 too_many_attempts`.
5. **Rate-limit requests**: per email (1 per 60 s, 5 per hour) and per IP.
   Answer `429 rate_limited` with `Retry-After`.
6. **No account enumeration**: `/auth/otp/request` answers 202 the same way
   whether or not the email has an account. Create the account on the first
   successful verify.
7. **Normalise emails** the same way as the app: trim and lower-case.
8. Send from the **configured sender** (see *Sending the codes* below), never
   from an address written into the code.
9. Put the code in the subject (`482913 is your TAGGIT code`) so iOS and
   Android can offer it as autofill above the keyboard.

### Sending the codes

The sender is configuration, so it can change per environment without a
release:

| Setting | Value for now | Notes |
|---|---|---|
| `MAIL_FROM` | `TAGGIT <karmanyasinghshekhawat64@gmail.com>` | The sender shown in the inbox. |
| `SMTP_HOST`, `SMTP_PORT` | `smtp.gmail.com`, `587` (STARTTLS) | |
| `SMTP_USERNAME` | `karmanyasinghshekhawat64@gmail.com` | |
| `SMTP_PASSWORD` | a Google **App Password** | Kept in the server's secret store: never in the repo, never in the app. |

Sending from a Gmail address works, with limits to plan for:

- The Google account needs **2-Step Verification** turned on before it can
  create an App Password (Google Account → Security → App passwords).
- Send through **Gmail's own SMTP server**. A service such as SES or SendGrid
  sending "from" an `@gmail.com` address fails authentication, so the codes
  land in spam or bounce.
- A free Gmail account has a daily sending cap (about 500 recipients), and
  Google can lock an account that sends automated mail at volume. That suits
  development, staging and an early launch. When volume grows, point
  `MAIL_FROM` at an address on your own domain (e.g. `no-reply@taggit.com`)
  sent through a transactional service (Amazon SES, Postmark, SendGrid) with
  **SPF, DKIM and DMARC** set up. Only these settings change.

The app never sends email itself: SMTP credentials shipped in an app can be
pulled out of it, and then anyone could send mail as that account.

### Tokens

| | Lifetime | Notes |
|---|---|---|
| Access token | 15 min | Signed JWT or opaque. Sent as `Authorization: Bearer …`. |
| Refresh token | 60 days | Random, opaque, **stored hashed**. Single use; every refresh returns a new one. Reusing a spent one revokes the whole family (it was stolen). |

`POST /auth/logout` revokes the refresh token in the body. `DELETE /me` deletes
the account, its TAGGITs and stored locations, and revokes every token.
Apple requires in-app account deletion for apps that create accounts. The
endpoint is in the contract; the app's *Delete account* button is still to do.

## Devices

- A TAGGIT's `id` is its Bluetooth address, `AA:BB:CC:DD:EE:FF`. One TAGGIT
  belongs to at most one account: registering a TAGGIT someone else owns is
  `409 device_registered_to_another_account`.
- `GET /devices` is the source of truth. When My TAGGITs opens, the app shows
  its local copy at once, then replaces it with the server's list (keeping
  whichever last-seen time is newer).
- `PUT /devices/{id}/last-seen` arrives at most every 30 s per TAGGIT while the
  app is scanning in the foreground, with the phone's location when location
  permission is granted. Keep the newest `seenAt`; ignore older reports.
  Failures are not shown to the user and the next report retries.
- `DELETE` of a TAGGIT that is already gone may answer 404; the app treats it
  as removed.

Location history is personal data. Decide on retention (for example keep only
the latest position per TAGGIT) and describe it in the privacy policy.

## Errors

Every error is RFC 9457 Problem Details with a stable `code`:

```json
{
  "type": "about:blank",
  "title": "Conflict",
  "status": 409,
  "code": "device_registered_to_another_account",
  "detail": "This TAGGIT is registered to another account."
}
```

The app branches on `code` and, for codes it doesn't know, shows `detail`, so
write `detail` for end users. Codes the app handles today:

| Code | Status | App behaviour |
|---|---|---|
| `invalid_code` | 400 | "That code is incorrect. Check your email and try again." |
| `code_expired` | 400 | "That code has expired. Request a new one." |
| `too_many_attempts` | 429 | "Too many attempts. Request a new code." |
| `rate_limited` | 429 | "Please wait a minute before trying again." |
| `invalid_refresh_token` | 401 | Signs the user out ("Your session has expired"). |
| `device_already_registered` | 409 | "This TAGGIT is already in your list." |
| `device_registered_to_another_account` | 409 | "This TAGGIT is registered to another account." |
| `device_not_found` | 404 | On remove: treated as removed. |
| `email_unavailable` | 503 | Shows `detail` ("We couldn't send the email just now…"). |

Any other 401 on an authenticated call triggers one token refresh, then
sign-out if that fails.

## Test sign-ins and app review

Email codes need a real inbox, which testers and store reviewers don't have:

- **Staging:** a configurable list of test emails whose code is always the
  same (for example `qa1@yourdomain.com` → `246810`), so QA and automated
  tests can sign in.
- **Production, for App Store and Google Play review:** one review account
  with a fixed code, holding a couple of demo TAGGITs. Its email and code go in
  App Store Connect (*Sign-in information*) and Play Console (*App access*).
  Keep it rate-limited and with no real user data. Without it, review is
  rejected because the reviewer can't sign in.

## Acceptance checklist

Check these against staging before the app switches over:

- [ ] `POST /auth/otp/request` answers the same 202 for a new and an existing email.
- [ ] A 6th code request for one email within an hour → `429 rate_limited` with `Retry-After`.
- [ ] Wrong code → `400 invalid_code`; after 5 wrong codes even the right one → `429 too_many_attempts`.
- [ ] A code older than 10 minutes, or used once already → `400 code_expired`.
- [ ] Right code → `200` with `accessToken`, `refreshToken`, `user`; a new email creates the account.
- [ ] The code email arrives in the inbox (not spam) from `MAIL_FROM`, with the code in the subject.
- [ ] Refresh returns a new pair; presenting the old refresh token again → `401` and the new one stops working too.
- [ ] Any authenticated endpoint without a token → `401` Problem Details.
- [ ] Registering the same TAGGIT twice → `409 device_already_registered`; from a second account → `409 device_registered_to_another_account`.
- [ ] A lower-case or colon-less id → `400 invalid_device_id`.
- [ ] `PUT …/last-seen` with an older `seenAt` → `204`, and `lastSeenAt` is unchanged.
- [ ] `DELETE /devices/{id}` → `204`; it leaves `GET /devices`, and another account can now register it.
- [ ] `DELETE /me` → `204`; its tokens stop working and its TAGGITs are free to register again.

## What the app team needs back

1. Staging and production base URLs (HTTPS, ending in `/v1`).
2. The staging test emails and their fixed codes.
3. The store-review account's email and code.
4. A note of anything in the contract you want changed, before it's built
   around. Changes go into `docs/api/openapi.yaml` and
   `lib/core/network/api_endpoints.dart` together.

Then run the **Taggit staging** configuration in Android Studio for an
end-to-end check.
