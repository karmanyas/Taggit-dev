import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';

export const CODE_TTL_MINUTES = 10;

/** Wrong codes allowed before the code is void. */
export const MAX_ATTEMPTS = 5;

/** Per email: one request a minute, five an hour. */
export const RESEND_AFTER_SECONDS = 60;
export const MAX_REQUESTS_PER_HOUR = 5;

/** Six digits from a cryptographically secure generator. */
export const generateCode = (): string => randomInt(0, 1_000_000).toString().padStart(6, '0');

/** What is stored instead of the code: HMAC-SHA-256 keyed by OTP_SECRET. */
export const hashCode = (secret: string, email: string, code: string): Buffer =>
  createHmac('sha256', secret).update(`${email}\n${code}`).digest();

/** Constant-time comparison. */
export function sameBytes(a: Buffer, b: Buffer): boolean {
  return a.length === b.length && timingSafeEqual(a, b);
}
