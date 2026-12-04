import type { FastifyInstance } from 'fastify';
import { afterEach, beforeEach } from 'vitest';
import { buildApp } from '../src/app.js';
import { loadConfig, type Config } from '../src/config.js';
import { createDb, type Db } from '../src/db.js';
import type { Mailer } from '../src/mail/mailer.js';
import { TEST_DATABASE_URL } from './database-url.js';

/** Records sign-in emails instead of sending them. */
export class FakeMailer implements Mailer {
  readonly sent: { to: string; code: string }[] = [];
  failing = false;

  async sendSignInCode(to: string, code: string): Promise<void> {
    if (this.failing) throw new Error('SMTP unavailable');
    this.sent.push({ to, code });
  }

  async verify(): Promise<void> {}

  close(): void {}

  lastCodeFor(email: string): string {
    const mail = this.sent.filter((m) => m.to === email).at(-1);
    if (!mail) throw new Error(`No code was sent to ${email}`);
    return mail.code;
  }
}

export function testConfig(env: Record<string, string> = {}): Config {
  return loadConfig({
    NODE_ENV: 'test',
    DATABASE_URL: TEST_DATABASE_URL,
    JWT_SECRET: 'test-jwt-secret-0123456789abcdef-0123456789',
    OTP_SECRET: 'test-otp-secret-0123456789abcdef-0123456789',
    MAIL_TRANSPORT: 'log',
    MAIL_FROM: 'TAGGIT <codes@taggit.test>',
    ...env,
  });
}

export interface TestContext {
  app: FastifyInstance;
  db: Db;
  mailer: FakeMailer;
}

/**
 * A fresh app on an emptied test database for every test.
 * Call at the top of a test file; read the context inside tests.
 */
export function useTestApp(env: Record<string, string> = {}): TestContext {
  const context = {} as TestContext;
  beforeEach(async () => {
    context.db = createDb(TEST_DATABASE_URL);
    await context.db.query(
      'truncate users, otp_codes, otp_requests, refresh_tokens, devices restart identity cascade',
    );
    context.mailer = new FakeMailer();
    context.app = await buildApp({ config: testConfig(env), db: context.db, mailer: context.mailer });
  });
  afterEach(async () => {
    await context.app.close();
    await context.db.end();
  });
  return context;
}

/** Lets the next code request through the per-email limit. */
export async function forgetCodeRequests(db: Db, email: string) {
  await db.query(
    `update otp_requests set requested_at = requested_at - interval '2 hours' where email = $1`,
    [email],
  );
}

export interface SignedIn {
  accessToken: string;
  refreshToken: string;
  user: { id: string; email: string };
  auth: { authorization: string };
}

/** Signs in through the real email-code flow. */
export async function signIn(context: TestContext, email: string): Promise<SignedIn> {
  await forgetCodeRequests(context.db, email);
  const requested = await context.app.inject({
    method: 'POST',
    url: '/v1/auth/otp/request',
    payload: { email },
  });
  if (requested.statusCode !== 202) throw new Error(`request: ${requested.body}`);
  const verified = await context.app.inject({
    method: 'POST',
    url: '/v1/auth/otp/verify',
    payload: { email, code: context.mailer.lastCodeFor(email) },
  });
  if (verified.statusCode !== 200) throw new Error(`verify: ${verified.body}`);
  const session = verified.json();
  return { ...session, auth: { authorization: `Bearer ${session.accessToken}` } };
}
