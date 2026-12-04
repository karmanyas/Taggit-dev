import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { jwtVerify, SignJWT } from 'jose';
import type { Db } from '../db.js';
import { ApiProblem } from '../lib/problem.js';

export const ACCESS_TOKEN_SECONDS = 15 * 60;
export const REFRESH_TOKEN_DAYS = 60;
const ISSUER = 'taggit-api';
const AUDIENCE = 'taggit-app';

/** `TokenPair` in docs/api/openapi.yaml. */
export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export const invalidRefreshToken = () =>
  new ApiProblem(401, 'invalid_refresh_token', 'Your session has expired. Please sign in again.');

const sha256 = (value: string) => createHash('sha256').update(value).digest();

/**
 * Access tokens: signed JWTs (HS256), 15 minutes. Refresh tokens: random,
 * stored hashed, 60 days, single use and rotated on every refresh; reusing a
 * spent one revokes the whole sign-in (it was probably stolen).
 */
export class Tokens {
  private readonly key: Uint8Array;

  constructor(
    private readonly db: Db,
    secret: string,
  ) {
    this.key = new TextEncoder().encode(secret);
  }

  /** A new pair. Without [familyId] this starts a new sign-in. */
  async issue(userId: string, familyId: string = randomUUID()): Promise<TokenPair> {
    const refreshToken = randomBytes(32).toString('base64url');
    await this.db.query(
      `insert into refresh_tokens (id, user_id, family_id, token_hash, expires_at)
       values ($1, $2, $3, $4, now() + make_interval(days => $5::int))`,
      [randomUUID(), userId, familyId, sha256(refreshToken), REFRESH_TOKEN_DAYS],
    );
    const accessToken = await new SignJWT({})
      .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
      .setSubject(userId)
      .setIssuer(ISSUER)
      .setAudience(AUDIENCE)
      .setIssuedAt()
      .setExpirationTime(`${ACCESS_TOKEN_SECONDS}s`)
      .setJti(randomUUID())
      .sign(this.key);
    return { accessToken, refreshToken, expiresIn: ACCESS_TOKEN_SECONDS };
  }

  /** Spends [refreshToken] and returns the next pair of the same sign-in. */
  async rotate(refreshToken: string): Promise<TokenPair> {
    const hash = sha256(refreshToken);
    const spent = await this.db.query<{ user_id: string; family_id: string }>(
      `update refresh_tokens set used_at = now()
       where token_hash = $1 and used_at is null and revoked_at is null and expires_at > now()
       returning user_id, family_id`,
      [hash],
    );
    const row = spent.rows[0];
    if (!row) {
      // Unknown, expired, revoked, or spent already. A spent one coming back
      // means two parties hold it: end that sign-in everywhere.
      await this.revokeFamilyOf(hash);
      throw invalidRefreshToken();
    }
    return this.issue(row.user_id, row.family_id);
  }

  /** Signs out the sign-in [refreshToken] belongs to. */
  async revoke(refreshToken: string): Promise<void> {
    await this.revokeFamilyOf(sha256(refreshToken));
  }

  /** The user id, or null when the token is missing, forged or expired. */
  async verifyAccess(token: string): Promise<string | null> {
    try {
      const { payload } = await jwtVerify(token, this.key, {
        issuer: ISSUER,
        audience: AUDIENCE,
        algorithms: ['HS256'],
      });
      return payload.sub ?? null;
    } catch {
      return null;
    }
  }

  private async revokeFamilyOf(hash: Buffer): Promise<void> {
    await this.db.query(
      `update refresh_tokens set revoked_at = now()
       where revoked_at is null
         and family_id = (select family_id from refresh_tokens where token_hash = $1)`,
      [hash],
    );
  }
}
