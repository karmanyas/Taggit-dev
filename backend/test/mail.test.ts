import type { AddressInfo } from 'node:net';
import { SMTPServer } from 'smtp-server';
import { afterEach, describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';
import { signInCodeMessage, SmtpMailer } from '../src/mail/mailer.js';

describe('the sign-in email', () => {
  it('puts the code in the subject, for autofill', () => {
    const message = signInCodeMessage('482913');
    expect(message.subject).toBe('482913 is your TAGGIT code');
    expect(message.text).toContain('482913');
    expect(message.text).toContain('10 minutes');
    expect(message.html).toContain('482913');
  });
});

describe('SmtpMailer', () => {
  let server: SMTPServer | undefined;
  afterEach(() => new Promise<void>((resolve) => (server ? server.close(() => resolve()) : resolve())));

  it('logs in with the configured account and sends from MAIL_FROM', async () => {
    const received: { user?: string; pass?: string; from?: string; to?: string[]; raw: string } = { raw: '' };
    server = new SMTPServer({
      authOptional: false,
      allowInsecureAuth: true,
      disabledCommands: ['STARTTLS'],
      onAuth(auth, _session, callback) {
        received.user = auth.username;
        received.pass = auth.password ?? undefined;
        callback(null, { user: auth.username });
      },
      onData(stream, session, callback) {
        received.from = session.envelope.mailFrom ? (session.envelope.mailFrom.address ?? undefined) : undefined;
        received.to = session.envelope.rcptTo.map((r) => r.address);
        stream.on('data', (chunk: Buffer) => (received.raw += chunk.toString()));
        stream.on('end', () => callback());
      },
    });
    await new Promise<void>((resolve) => server!.listen(0, '127.0.0.1', resolve));
    const port = (server.server.address() as AddressInfo).port;

    const mailer = new SmtpMailer(
      'TAGGIT <codes@taggit.test>',
      { host: '127.0.0.1', port, username: 'codes@taggit.test', password: 'app-password' },
      { ignoreTLS: true, pool: false },
    );
    await mailer.sendSignInCode('jane@example.com', '482913');
    mailer.close();

    expect(received.user).toBe('codes@taggit.test');
    expect(received.pass).toBe('app-password');
    expect(received.from).toBe('codes@taggit.test');
    expect(received.to).toEqual(['jane@example.com']);
    expect(received.raw).toContain('Subject: 482913 is your TAGGIT code');
    expect(received.raw).toContain('From: TAGGIT <codes@taggit.test>');
  });
});

describe('configuration', () => {
  const base = {
    DATABASE_URL: 'postgres://x',
    JWT_SECRET: 'j'.repeat(32),
    OTP_SECRET: 'o'.repeat(32),
    MAIL_FROM: 'TAGGIT <you@gmail.com>',
  };

  const problemsOf = (env: Record<string, string>) => {
    try {
      loadConfig(env);
    } catch (error) {
      return (error as Error).message;
    }
    throw new Error('expected a configuration error');
  };

  it('needs SMTP settings when sending email, and lists every problem', () => {
    const problems = problemsOf({ ...base, MAIL_TRANSPORT: 'smtp' });
    expect(problems).toContain('SMTP_HOST is not set');
    expect(problems).toContain('SMTP_USERNAME is not set');
    expect(problems).toContain('SMTP_PASSWORD is not set');
  });

  it('refuses to print codes instead of emailing them in production', () => {
    expect(() => loadConfig({ ...base, NODE_ENV: 'production', MAIL_TRANSPORT: 'log' })).toThrow(
      /must be "smtp" in production/,
    );
  });

  it('drops the spaces Google shows in App Passwords', () => {
    const config = loadConfig({
      ...base,
      MAIL_TRANSPORT: 'smtp',
      SMTP_HOST: 'smtp.gmail.com',
      SMTP_USERNAME: 'you@gmail.com',
      SMTP_PASSWORD: 'abcd efgh ijkl mnop',
    });
    expect(config.mail.smtp.password).toBe('abcdefghijklmnop');
  });

  it('rejects short secrets and malformed test accounts', () => {
    const problems = problemsOf({ ...base, JWT_SECRET: 'short', TEST_ACCOUNTS: 'qa@x.com:12' });
    expect(problems).toContain('JWT_SECRET must be at least 32 characters');
    expect(problems).toContain('TEST_ACCOUNTS entry "qa@x.com:12"');
  });
});
