import { randomUUID } from 'node:crypto';
import type { FastifyInstance, FastifyRequest } from 'fastify';
import type { Config } from '../config.js';
import type { Db } from '../db.js';
import { bodyOf, codeField, emailField } from '../lib/input.js';
import { ApiProblem } from '../lib/problem.js';
import type { RateLimiter } from '../lib/rate-limiter.js';
import type { Mailer } from '../mail/mailer.js';
import {
  CODE_TTL_MINUTES,
  generateCode,
  hashCode,
  MAX_ATTEMPTS,
  MAX_REQUESTS_PER_HOUR,
  RESEND_AFTER_SECONDS,
  sameBytes,
} from './otp.js';
import { invalidRefreshToken, type Tokens } from './tokens.js';
import { toUserJson, type UserRow } from '../account/routes.js';

export interface AuthDeps {
  config: Config;
  db: Db;
  mailer: Mailer;
  tokens: Tokens;
  /** Per client IP: code requests, and code checks. */
  limiters: { request: RateLimiter; verify: RateLimiter };
}

const invalidCode = () =>
  new ApiProblem(400, 'invalid_code', 'That code is incorrect. Check your email and try again.');
const codeExpired = () =>
  new ApiProblem(400, 'code_expired', 'That code has expired. Request a new one.');
const tooManyAttempts = () =>
  new ApiProblem(429, 'too_many_attempts', 'Too many attempts. Request a new code.');
const rateLimited = (seconds: number) =>
  new ApiProblem(429, 'rate_limited', 'Please wait a moment before trying again.', {
    retryAfterSeconds: seconds,
  });

function limitByIp(limiter: RateLimiter, request: FastifyRequest) {
  const wait = limiter.take(request.ip);
  if (wait > 0) throw rateLimited(wait);
}

export function authRoutes(app: FastifyInstance, deps: AuthDeps) {
  const { config, db, mailer, tokens, limiters } = deps;

  /**
   * Emails a code. Answers 202 the same way whether or not the email has an
   * account, so nobody can probe which emails are registered.
   */
  app.post('/auth/otp/request', async (request, reply) => {
    limitByIp(limiters.request, request);
    const email = emailField(bodyOf(request).email);

    // QA and store-review accounts use their fixed code: nothing to send.
    if (!config.testAccounts.has(email)) {
      const wait = await secondsUntilNextCode(db, email);
      if (wait > 0) throw rateLimited(wait);

      const code = generateCode();
      await db.query(
        `insert into otp_codes (email, code_hash, attempts, expires_at)
         values ($1, $2, 0, now() + make_interval(mins => $3::int))
         on conflict (email) do update
           set code_hash = excluded.code_hash, attempts = 0,
               expires_at = excluded.expires_at, created_at = now()`,
        [email, hashCode(config.otpSecret, email, code), CODE_TTL_MINUTES],
      );
      const logged = await db.query<{ id: string }>(
        'insert into otp_requests (email) values ($1) returning id',
        [email],
      );
      try {
        await mailer.sendSignInCode(email, code);
      } catch (error) {
        request.log.error({ err: error }, 'Sending the sign-in code failed');
        // Nothing was sent: don't hold it against the user's rate limit.
        await db.query('delete from otp_requests where id = $1', [logged.rows[0]!.id]);
        await db.query('delete from otp_codes where email = $1', [email]);
        throw new ApiProblem(
          503,
          'email_unavailable',
          "We couldn't send the email just now. Please try again in a minute.",
        );
      }
    }
    return reply.status(202).send({ resendAfterSeconds: RESEND_AFTER_SECONDS });
  });

  /** Exchanges the code for a session; creates the account on first sign-in. */
  app.post('/auth/otp/verify', async (request) => {
    limitByIp(limiters.verify, request);
    const body = bodyOf(request);
    const email = emailField(body.email);
    const code = codeField(body.code);

    const fixed = config.testAccounts.get(email);
    if (fixed !== undefined) {
      if (!sameBytes(Buffer.from(code), Buffer.from(fixed))) throw invalidCode();
    } else {
      await checkCode(db, config.otpSecret, email, code);
    }

    const user = await db.query<UserRow>(
      `insert into users (id, email) values ($1, $2)
       on conflict (email) do update set last_sign_in_at = now()
       returning id, email, display_name`,
      [randomUUID(), email],
    );
    const row = user.rows[0]!;
    return { ...(await tokens.issue(row.id)), user: toUserJson(row) };
  });

  app.post('/auth/token/refresh', async (request) => {
    const refreshToken = bodyOf(request).refreshToken;
    if (typeof refreshToken !== 'string' || refreshToken.length === 0 || refreshToken.length > 200) {
      throw invalidRefreshToken();
    }
    return tokens.rotate(refreshToken);
  });

  /** Ends the sign-in the refresh token belongs to. Always 204. */
  app.post('/auth/logout', async (request, reply) => {
    const body = request.body;
    const refreshToken =
      typeof body === 'object' && body !== null
        ? (body as Record<string, unknown>).refreshToken
        : undefined;
    if (typeof refreshToken === 'string' && refreshToken.length > 0 && refreshToken.length <= 200) {
      await tokens.revoke(refreshToken);
    }
    return reply.status(204).send();
  });
}

/** Per email: one code a minute and five an hour. 0 when a code may be sent. */
async function secondsUntilNextCode(db: Db, email: string): Promise<number> {
  const result = await db.query<{ count: number; wait_minute: number | null; wait_hour: number | null }>(
    `select count(*)::int as count,
            ceil(extract(epoch from max(requested_at) + make_interval(secs => $2::int) - now()))::int as wait_minute,
            ceil(extract(epoch from min(requested_at) + interval '1 hour' - now()))::int as wait_hour
     from otp_requests
     where email = $1 and requested_at > now() - interval '1 hour'`,
    [email, RESEND_AFTER_SECONDS],
  );
  const { count, wait_minute, wait_hour } = result.rows[0]!;
  const waits = [wait_minute ?? 0];
  if (count >= MAX_REQUESTS_PER_HOUR) waits.push(wait_hour ?? 0);
  return Math.max(0, ...waits);
}

/**
 * Checks and spends the code. Every check counts as an attempt (atomically, so
 * parallel guesses can't exceed the limit); the right code within the limit
 * signs in and deletes the code, so it works once.
 */
async function checkCode(db: Db, secret: string, email: string, code: string): Promise<void> {
  const attempt = await db.query<{ code_hash: Buffer; attempts: number }>(
    `update otp_codes set attempts = attempts + 1
     where email = $1 and expires_at > now()
     returning code_hash, attempts`,
    [email],
  );
  const row = attempt.rows[0];
  if (!row) throw codeExpired(); // never requested, expired, or used already
  if (row.attempts > MAX_ATTEMPTS) throw tooManyAttempts();
  if (!sameBytes(row.code_hash, hashCode(secret, email, code))) {
    throw row.attempts >= MAX_ATTEMPTS ? tooManyAttempts() : invalidCode();
  }
  const spent = await db.query('delete from otp_codes where email = $1 and code_hash = $2', [
    email,
    row.code_hash,
  ]);
  if (spent.rowCount === 0) throw codeExpired(); // used by a parallel request
}
