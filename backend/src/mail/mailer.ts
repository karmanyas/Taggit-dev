import nodemailer from 'nodemailer';
import type { MailConfig, SmtpSettings } from '../config.js';
import { CODE_TTL_MINUTES } from '../auth/otp.js';

/** Sends the emails the API needs. */
export interface Mailer {
  sendSignInCode(to: string, code: string): Promise<void>;
  /** Connects and logs in, to report bad settings at startup. */
  verify(): Promise<void>;
  close(): void;
}

/**
 * The sign-in email. The code goes in the subject so iOS and Android offer it
 * as autofill above the keyboard.
 */
export function signInCodeMessage(code: string) {
  const subject = `${code} is your TAGGIT code`;
  const text = [
    `Your TAGGIT sign-in code is ${code}.`,
    '',
    `It expires in ${CODE_TTL_MINUTES} minutes and works once.`,
    '',
    "If you didn't try to sign in to TAGGIT, you can ignore this email.",
    'Nobody can sign in without this code.',
  ].join('\n');
  const html = `<!doctype html>
<html><body style="margin:0;padding:24px;background:#f4f5f7;font-family:Arial,Helvetica,sans-serif;color:#111">
<div style="max-width:420px;margin:0 auto;background:#fff;border-radius:16px;padding:32px">
<div style="font-size:24px;font-weight:800;letter-spacing:1px"><span style="color:#E5252A">T</span>AGGIT</div>
<p style="font-size:15px;line-height:1.5;margin:24px 0 8px">Your sign-in code:</p>
<div style="font-size:36px;font-weight:700;letter-spacing:8px;margin:0 0 24px">${code}</div>
<p style="font-size:14px;line-height:1.5;color:#555;margin:0">It expires in ${CODE_TTL_MINUTES} minutes and works once.
If you didn't try to sign in to TAGGIT, you can ignore this email: nobody can sign in without this code.</p>
</div></body></html>`;
  return { subject, text, html };
}

/** Real email over SMTP, e.g. Gmail (smtp.gmail.com:587 with an App Password). */
export class SmtpMailer implements Mailer {
  private readonly transporter;

  constructor(
    private readonly from: string,
    smtp: SmtpSettings,
    /** Extra Nodemailer options (tests use a local SMTP server without TLS). */
    extra: Record<string, unknown> = {},
  ) {
    this.transporter = nodemailer.createTransport({
      host: smtp.host,
      port: smtp.port,
      secure: smtp.port === 465,
      requireTLS: smtp.port === 587,
      auth: { user: smtp.username, pass: smtp.password },
      // Keep a warm connection so codes go out within a second or two.
      pool: true,
      maxConnections: 2,
      connectionTimeout: 10_000,
      greetingTimeout: 10_000,
      socketTimeout: 20_000,
      ...extra,
    });
  }

  async sendSignInCode(to: string, code: string): Promise<void> {
    await this.transporter.sendMail({ from: this.from, to, ...signInCodeMessage(code) });
  }

  async verify(): Promise<void> {
    await this.transporter.verify();
  }

  close(): void {
    this.transporter.close();
  }
}

/** Development without email credentials: prints the code instead of sending it. */
export class LogMailer implements Mailer {
  constructor(private readonly print: (line: string) => void = console.info) {}

  async sendSignInCode(to: string, code: string): Promise<void> {
    this.print(`\n  Sign-in code for ${to}: ${code}   (MAIL_TRANSPORT=log, no email sent)\n`);
  }

  async verify(): Promise<void> {}

  close(): void {}
}

export function createMailer(config: MailConfig): Mailer {
  return config.transport === 'smtp' ? new SmtpMailer(config.from, config.smtp) : new LogMailer();
}
