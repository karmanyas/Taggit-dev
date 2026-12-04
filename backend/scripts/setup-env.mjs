// Creates .env from .env.example with freshly generated secrets.
// Leaves an existing .env alone. Prints no secrets.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const envPath = fileURLToPath(new URL('../.env', import.meta.url));
const examplePath = fileURLToPath(new URL('../.env.example', import.meta.url));

if (existsSync(envPath)) {
  console.log('.env already exists; nothing changed.');
  process.exit(0);
}

const secret = () => randomBytes(48).toString('base64url');
const env = readFileSync(examplePath, 'utf8')
  .replace(/^JWT_SECRET=$/m, `JWT_SECRET=${secret()}`)
  .replace(/^OTP_SECRET=$/m, `OTP_SECRET=${secret()}`);
writeFileSync(envPath, env, { encoding: 'utf8', mode: 0o600 });

console.log('Created .env with new JWT_SECRET and OTP_SECRET.');
console.log('Sign-in codes are printed in the server console (MAIL_TRANSPORT=log).');
console.log('To email them, put your Google App Password in SMTP_PASSWORD and set MAIL_TRANSPORT=smtp.');
