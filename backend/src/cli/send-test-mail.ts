/**
 * Checks the email settings in .env by sending a sample sign-in email:
 *   npm run mail:test -- you@example.com
 */
import { generateCode } from '../auth/otp.js';
import { ConfigError, isEmail, loadConfig, normalizeEmail } from '../config.js';
import { SmtpMailer } from '../mail/mailer.js';

const to = normalizeEmail(process.argv[2] ?? '');
if (!isEmail(to)) {
  console.error('Usage: npm run mail:test -- you@example.com');
  process.exit(1);
}

try {
  const { mail } = loadConfig({ ...process.env, MAIL_TRANSPORT: 'smtp' });
  const mailer = new SmtpMailer(mail.from, mail.smtp);
  try {
    await mailer.verify();
    console.log(`Signed in to ${mail.smtp.host} as ${mail.smtp.username}.`);
    await mailer.sendSignInCode(to, generateCode());
    console.log(`Sent a sample sign-in email from ${mail.from} to ${to}.`);
  } finally {
    mailer.close();
  }
} catch (error) {
  console.error(error instanceof ConfigError ? error.message : `Failed: ${String(error)}`);
  process.exit(1);
}
