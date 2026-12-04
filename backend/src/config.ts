/** Everything the server reads from the environment (`.env` in development). */
export interface Config {
  production: boolean;
  host: string;
  port: number;
  databaseUrl: string;
  /** Signs access tokens (HS256). At least 32 characters. */
  jwtSecret: string;
  /** Keys the HMAC that sign-in codes are stored under. At least 32 characters. */
  otpSecret: string;
  /** Behind a load balancer: take the client IP from X-Forwarded-For. */
  trustProxy: boolean;
  mail: MailConfig;
  /**
   * Email → fixed code, for QA and app-store review: no email is sent and the
   * fixed code always works. Empty unless TEST_ACCOUNTS is set.
   */
  testAccounts: ReadonlyMap<string, string>;
}

export interface MailConfig {
  /** `smtp` sends real email; `log` prints the code to the console instead. */
  transport: 'smtp' | 'log';
  /** The sender shown in the inbox, e.g. `TAGGIT <you@gmail.com>`. */
  from: string;
  smtp: SmtpSettings;
}

export interface SmtpSettings {
  host: string;
  port: number;
  username: string;
  password: string;
}

export class ConfigError extends Error {}

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

/** Trims and lower-cases, the same way the app does. */
export const normalizeEmail = (value: string) => value.trim().toLowerCase();

export const isEmail = (value: string) => value.length <= 254 && EMAIL.test(value);

/** Throws a [ConfigError] listing every problem at once. */
export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const problems: string[] = [];
  const production = env.NODE_ENV === 'production';

  const get = (name: string): string | undefined => {
    const value = env[name]?.trim();
    return value ? value : undefined;
  };
  const required = (name: string): string => {
    const value = get(name);
    if (value === undefined) problems.push(`${name} is not set`);
    return value ?? '';
  };
  const secret = (name: string): string => {
    const value = required(name);
    if (value && value.length < 32) problems.push(`${name} must be at least 32 characters`);
    return value;
  };
  const port = (name: string, fallback: number): number => {
    const raw = get(name);
    if (raw === undefined) return fallback;
    const value = Number(raw);
    if (!Number.isInteger(value) || value < 1 || value > 65535) {
      problems.push(`${name} must be a port number`);
    }
    return value;
  };

  const transport = get('MAIL_TRANSPORT') ?? (production ? 'smtp' : 'log');
  if (transport !== 'smtp' && transport !== 'log') {
    problems.push('MAIL_TRANSPORT must be "smtp" or "log"');
  } else if (production && transport !== 'smtp') {
    problems.push('MAIL_TRANSPORT must be "smtp" in production');
  }
  const sending = transport === 'smtp';
  const smtpHost = sending ? required('SMTP_HOST') : (get('SMTP_HOST') ?? '');
  const password = sending ? required('SMTP_PASSWORD') : (get('SMTP_PASSWORD') ?? '');
  const smtp: SmtpSettings = {
    host: smtpHost,
    port: port('SMTP_PORT', 587),
    username: sending ? required('SMTP_USERNAME') : (get('SMTP_USERNAME') ?? ''),
    // Google shows App Passwords in groups of four ("abcd efgh ..."); the
    // spaces are not part of the password.
    password: smtpHost.endsWith('gmail.com') ? password.replace(/\s+/g, '') : password,
  };

  const testAccounts = new Map<string, string>();
  for (const entry of (get('TEST_ACCOUNTS') ?? '').split(',')) {
    if (!entry.trim()) continue;
    const separator = entry.lastIndexOf(':');
    const email = normalizeEmail(entry.slice(0, separator));
    const code = entry.slice(separator + 1).trim();
    if (separator < 0 || !isEmail(email) || !/^\d{6}$/.test(code)) {
      problems.push(`TEST_ACCOUNTS entry "${entry.trim()}" must look like email:123456`);
    } else {
      testAccounts.set(email, code);
    }
  }

  const config: Config = {
    production,
    host: get('HOST') ?? '127.0.0.1',
    port: port('PORT', 8080),
    databaseUrl: required('DATABASE_URL'),
    jwtSecret: secret('JWT_SECRET'),
    otpSecret: secret('OTP_SECRET'),
    trustProxy: get('TRUST_PROXY') === 'true',
    mail: { transport: sending ? 'smtp' : 'log', from: required('MAIL_FROM'), smtp },
    testAccounts,
  };

  if (problems.length > 0) {
    throw new ConfigError(`Configuration problems (see .env.example):\n- ${problems.join('\n- ')}`);
  }
  return config;
}
