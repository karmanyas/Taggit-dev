# TAGGIT backend

The API the TAGGIT app signs in with and keeps each user's TAGGITs in. It
implements [`docs/api/openapi.yaml`](../docs/api/openapi.yaml); the security
rules are in [`docs/API.md`](../docs/API.md).

- **Sign-in by email code:** `POST /v1/auth/otp/request` emails a 6-digit code
  (through Gmail or any SMTP server), and `POST /v1/auth/otp/verify` exchanges
  it for tokens. The account is created on the first sign-in.
- **Tokens:** 15-minute access tokens (JWT), plus 60-day refresh tokens that
  work once and are replaced on every refresh. Reusing an old refresh token
  ends that sign-in.
- **Account and TAGGITs:** `GET/DELETE /v1/me`, `GET/POST /v1/devices`, and
  `PATCH/DELETE /v1/devices/{id}`. Last-seen reports go to
  `PUT /v1/devices/{id}/last-seen`.

Node.js 22 · TypeScript · Fastify · PostgreSQL · Nodemailer.

## Run it on your PC

```powershell
cd backend
npm install
npm run setup      # creates .env with fresh secrets (once)
npm run dev        # starts the database if needed, then the API on http://127.0.0.1:8080
```

The database is a private PostgreSQL for this project on port 5433. It uses the PostgreSQL already installed on the PC (`C:\Program
Files\PostgreSQL\<version>\bin`), keeps its data in `backend/.pgdata`, and needs
no password. `npm run db:start` / `npm run db:stop` start and stop it on its own.

Until email is set up, `.env` has `MAIL_TRANSPORT=log`: codes aren't emailed,
they appear in the `npm run dev` window:

```
  Sign-in code for jane@example.com: 482913   (MAIL_TRANSPORT=log, no email sent)
```

### Point the app at it

- **Android emulator:** run the **Taggit local API** configuration in Android
  Studio (`config/env.local.json`). The emulator reaches your PC as `10.0.2.2`.
- **Real phone on the same Wi-Fi:** in `.env` set `HOST=0.0.0.0`, allow Node.js
  through Windows Firewall when asked, and put `http://<your PC's IP>:8080/v1`
  in `API_BASE_URL` in `config/env.local.json`. Plain `http` only works in
  debug builds.

## Send the codes through Gmail

1. Sign in to the Google account you send from
   (`karmanyasinghshekhawat64@gmail.com`).
2. Turn on **2-Step Verification**: Google Account → Security.
3. Create an **App Password**: Google Account → Security → 2-Step Verification
   → App passwords (or go to https://myaccount.google.com/apppasswords). Name it
   "TAGGIT". Google shows a 16-character password once.
4. In `backend/.env`, paste it after `SMTP_PASSWORD=` (the spaces don't
   matter), and set `MAIL_TRANSPORT=smtp`.
5. Check it: `npm run mail:test -- you@example.com` signs in to Gmail and sends
   a sample code email.
6. Restart `npm run dev`. The log says `Email: signed in to smtp.gmail.com`.

The App Password stays in `.env`, which git ignores. Never put it in the app or
in a chat. To revoke it, delete it on the same Google page.

The sender is configuration (`MAIL_FROM`, `SMTP_*`), so moving to another
address or provider is a `.env` change. A free Gmail account sends to about
500 recipients a day. For more, use an address on your own domain through
Amazon SES, Postmark or SendGrid, with SPF, DKIM and DMARC set up.

## Tests

```powershell
npm test           # 40 tests against a test database (starts the local one if needed)
npm run typecheck
```

They cover the email-code rules (expiry, single use, five attempts, the rate
limits, no account enumeration), token rotation and reuse detection, every
TAGGIT endpoint, and sending through a real SMTP conversation. CI runs them on
every push.

## Settings (`.env`)

| Setting | What it is |
|---|---|
| `DATABASE_URL` | PostgreSQL 14+ connection string. Tables are created on start-up (`migrations/`). |
| `JWT_SECRET`, `OTP_SECRET` | Random, 32+ characters (`npm run setup` makes them). Changing `JWT_SECRET` signs everyone out. |
| `MAIL_TRANSPORT` | `smtp` to email codes, `log` to print them. Production refuses `log`. |
| `MAIL_FROM` | Sender shown in the inbox. |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | Mail server login. Port 587 uses STARTTLS, 465 uses TLS. |
| `TEST_ACCOUNTS` | `email:123456,…`: sign-ins with a fixed code and no email, for QA and app-store review. Leave empty otherwise. |
| `HOST`, `PORT` | Where to listen (default `127.0.0.1:8080`). |
| `TRUST_PROXY` | `true` behind a load balancer, so rate limits see the real client IP. |

## Hosting on AWS (Lightsail)

The live API runs in AWS account `856716755239` (local AWS CLI profile
`SAP`), region `ap-south-1` (Mumbai):

**https://taggit.1x0f8pnm9r9ny.ap-south-1.cs.amazonlightsail.com/v1**

| Piece | AWS resource | About |
|---|---|---|
| API | Lightsail container service `taggit` (nano, 1 container, HTTPS) | $7/month |
| Database | Lightsail PostgreSQL 18 `Taggit-db` (micro, private, encrypted, daily snapshots) | $15/month |
| Images | Amazon ECR repository `taggit` (keeps the last 10) | cents |
| Settings | Systems Manager Parameter Store, `/Taggit/*` (secrets encrypted) | free |

Everything is tagged `Project=Taggit`.

**Deploy a new version** (Docker Desktop running):

```powershell
cd backend
$env:AWS_PROFILE = "SAP"; npm run deploy
```

It builds the image, pushes it to ECR, deploys it with the settings from
Parameter Store, and waits until the new version passes its health check.
Lightsail keeps the previous version running if the new one fails.

**Change a setting or secret**, then run `npm run deploy`:

```powershell
aws ssm put-parameter --profile SAP --region ap-south-1 --name /Taggit/TEST_ACCOUNTS --type String --value "review@example.com:135790" --overwrite
```

Parameters: `DB_PASSWORD`, `JWT_SECRET`, `OTP_SECRET`, `SMTP_PASSWORD`
(SecureString) and `MAIL_FROM`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`,
optional `TEST_ACCOUNTS` (String). A new Gmail App Password goes in
`/Taggit/SMTP_PASSWORD`. To change the database password, also run
`aws lightsail update-relational-database --relational-database-name Taggit-db --master-user-password ...`.

**Logs:**

```powershell
aws lightsail get-container-log --profile SAP --region ap-south-1 --service-name taggit --container-name api
```

Lightsail passes settings to the container as environment variables, which
people with Lightsail access to the account can see in its console.

## Other hosts

Any Node.js 22 host with PostgreSQL works (Render, Railway, Fly.io, a VM,
Cloud Run, ...), with the Dockerfile or directly:

```powershell
npm ci
npm run build
npm start          # NODE_ENV=production and the settings above, as environment variables
```

- HTTPS comes from the host or a reverse proxy; set `TRUST_PROXY=true` behind one.
- `GET /health` answers `{"status":"ok"}` when the database is reachable.
- The per-IP rate limit is kept in memory. With more than one instance, move it
  to a shared store such as Redis (the per-email limits are in the database).
- Then put the public URL, ending in `/v1`, in `config/env.staging.json` /
  `env.prod.json` in the app.
