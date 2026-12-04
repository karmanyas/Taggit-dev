import { describe, expect, it } from 'vitest';
import { forgetCodeRequests, signIn, useTestApp } from './helpers.js';

const jane = 'jane@example.com';

describe('POST /v1/auth/otp/request', () => {
  const t = useTestApp();

  const request = (email: unknown, remoteAddress?: string) =>
    t.app.inject({
      method: 'POST',
      url: '/v1/auth/otp/request',
      payload: { email },
      ...(remoteAddress ? { remoteAddress } : {}),
    });

  it('emails a 6-digit code and stores only its hash', async () => {
    const response = await request('  Jane@Example.com ');

    expect(response.statusCode).toBe(202);
    expect(response.json()).toEqual({ resendAfterSeconds: 60 });
    const code = t.mailer.lastCodeFor(jane);
    expect(code).toMatch(/^\d{6}$/);
    const stored = await t.db.query('select code_hash from otp_codes where email = $1', [jane]);
    expect(stored.rows[0].code_hash).toHaveLength(32);
    expect(stored.rows[0].code_hash.toString('latin1')).not.toContain(code);
  });

  it('answers the same for an unknown email and creates no account yet', async () => {
    await signIn(t, 'known@example.com');

    const unknown = await request('nobody@example.com');
    await forgetCodeRequests(t.db, 'known@example.com');
    const known = await request('known@example.com');

    expect(unknown.statusCode).toBe(202);
    expect(known.statusCode).toBe(202);
    expect(unknown.body).toBe(known.body);
    const users = await t.db.query('select email from users');
    expect(users.rows.map((r) => r.email)).toEqual(['known@example.com']);
  });

  it('rejects a malformed email as validation_failed', async () => {
    const response = await request('not-an-email');

    expect(response.statusCode).toBe(400);
    expect(response.headers['content-type']).toContain('application/problem+json');
    expect(response.json()).toMatchObject({
      status: 400,
      code: 'validation_failed',
      errors: { email: 'Enter a valid email address.' },
    });
  });

  it('allows one code a minute per email, with Retry-After', async () => {
    await request(jane);
    const again = await request(jane);

    expect(again.statusCode).toBe(429);
    expect(again.json().code).toBe('rate_limited');
    const retryAfter = Number(again.headers['retry-after']);
    expect(retryAfter).toBeGreaterThan(50);
    expect(retryAfter).toBeLessThanOrEqual(60);
  });

  it('allows five codes an hour per email', async () => {
    for (let i = 0; i < 5; i++) {
      expect((await request(jane)).statusCode).toBe(202);
      await t.db.query(
        `update otp_requests set requested_at = requested_at - interval '2 minutes' where email = $1`,
        [jane],
      );
    }
    const sixth = await request(jane);

    expect(sixth.statusCode).toBe(429);
    expect(sixth.json().code).toBe('rate_limited');
    expect(Number(sixth.headers['retry-after'])).toBeGreaterThan(60 * 40);
  });

  it('limits code requests per IP address across emails', async () => {
    for (let i = 0; i < 10; i++) {
      expect((await request(`user${i}@example.com`, '203.0.113.7')).statusCode).toBe(202);
    }
    expect((await request('user10@example.com', '203.0.113.7')).statusCode).toBe(429);
    expect((await request('user10@example.com', '203.0.113.8')).statusCode).toBe(202);
  });

  it('reports a failed email as 503, without using up the rate limit', async () => {
    t.mailer.failing = true;
    const failed = await request(jane);

    expect(failed.statusCode).toBe(503);
    expect(failed.json().code).toBe('email_unavailable');

    t.mailer.failing = false;
    expect((await request(jane)).statusCode).toBe(202);
  });
});

describe('POST /v1/auth/otp/verify', () => {
  const t = useTestApp({ TEST_ACCOUNTS: 'review@example.com:135790' });

  const requestCode = async (email = jane) => {
    await forgetCodeRequests(t.db, email);
    await t.app.inject({ method: 'POST', url: '/v1/auth/otp/request', payload: { email } });
    return t.mailer.sent.at(-1)?.code ?? '';
  };
  const verify = (code: string, email = jane) =>
    t.app.inject({ method: 'POST', url: '/v1/auth/otp/verify', payload: { email, code } });
  const wrong = (code: string) => (code === '000000' ? '111111' : '000000');

  it('signs in with the right code and creates the account once', async () => {
    const first = await verify(await requestCode());

    expect(first.statusCode).toBe(200);
    const session = first.json();
    expect(session).toMatchObject({
      expiresIn: 900,
      user: { email: jane, displayName: null, avatarUrl: null },
    });
    expect(session.accessToken).toBeTypeOf('string');
    expect(session.refreshToken).toBeTypeOf('string');

    const second = await verify(await requestCode());
    expect(second.json().user.id).toBe(session.user.id);
  });

  it('accepts a code only once', async () => {
    const code = await requestCode();
    await verify(code);

    const reused = await verify(code);
    expect(reused.statusCode).toBe(400);
    expect(reused.json().code).toBe('code_expired');
  });

  it('rejects a code older than 10 minutes', async () => {
    const code = await requestCode();
    await t.db.query(`update otp_codes set expires_at = now() - interval '1 second'`);

    const response = await verify(code);
    expect(response.statusCode).toBe(400);
    expect(response.json().code).toBe('code_expired');
  });

  it('only the newest code works', async () => {
    const old = await requestCode();
    const current = await requestCode();
    if (old === current) return; // one-in-a-million collision

    expect((await verify(old)).json().code).toBe('invalid_code');
    expect((await verify(current)).statusCode).toBe(200);
  });

  it('voids the code after five wrong attempts', async () => {
    const code = await requestCode();
    for (let i = 0; i < 4; i++) {
      const response = await verify(wrong(code));
      expect(response.statusCode).toBe(400);
      expect(response.json().code).toBe('invalid_code');
    }
    const fifth = await verify(wrong(code));
    expect(fifth.statusCode).toBe(429);
    expect(fifth.json().code).toBe('too_many_attempts');

    const right = await verify(code);
    expect(right.statusCode).toBe(429);
    expect(right.json().code).toBe('too_many_attempts');
  });

  it('asks for the 6 digits when the code is malformed', async () => {
    const response = await verify('12ab');
    expect(response.statusCode).toBe(400);
    expect(response.json().errors).toEqual({ code: 'Enter the 6-digit code from the email.' });
  });

  it('test accounts use their fixed code and get no email', async () => {
    await requestCode('review@example.com');
    expect(t.mailer.sent).toHaveLength(0);

    expect((await verify('123456', 'review@example.com')).json().code).toBe('invalid_code');
    expect((await verify('135790', 'review@example.com')).statusCode).toBe(200);
  });
});

describe('refresh tokens', () => {
  const t = useTestApp();

  const refresh = (refreshToken: string) =>
    t.app.inject({ method: 'POST', url: '/v1/auth/token/refresh', payload: { refreshToken } });

  it('rotates: each refresh token works once and returns a new pair', async () => {
    const session = await signIn(t, jane);

    const first = await refresh(session.refreshToken);
    expect(first.statusCode).toBe(200);
    const pair = first.json();
    expect(pair.refreshToken).not.toBe(session.refreshToken);

    const me = await t.app.inject({
      url: '/v1/me',
      headers: { authorization: `Bearer ${pair.accessToken}` },
    });
    expect(me.statusCode).toBe(200);
  });

  it('reusing a spent token ends the whole sign-in', async () => {
    const session = await signIn(t, jane);
    const next = (await refresh(session.refreshToken)).json();

    const replay = await refresh(session.refreshToken);
    expect(replay.statusCode).toBe(401);
    expect(replay.json().code).toBe('invalid_refresh_token');

    expect((await refresh(next.refreshToken)).statusCode).toBe(401);
  });

  it('other sign-ins of the same user are unaffected', async () => {
    const phone = await signIn(t, jane);
    const tablet = await signIn(t, jane);
    await refresh(phone.refreshToken);
    await refresh(phone.refreshToken); // reuse: revokes the phone's sign-in

    expect((await refresh(tablet.refreshToken)).statusCode).toBe(200);
  });

  it('unknown tokens are invalid_refresh_token', async () => {
    const response = await refresh('nope');
    expect(response.statusCode).toBe(401);
    expect(response.json().code).toBe('invalid_refresh_token');
  });

  it('logout revokes the refresh token', async () => {
    const session = await signIn(t, jane);

    const out = await t.app.inject({
      method: 'POST',
      url: '/v1/auth/logout',
      headers: session.auth,
      payload: { refreshToken: session.refreshToken },
    });
    expect(out.statusCode).toBe(204);
    expect((await refresh(session.refreshToken)).statusCode).toBe(401);
  });
});
