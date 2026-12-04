import type { FastifyRequest } from 'fastify';
import type { Db } from '../db.js';
import { ApiProblem } from '../lib/problem.js';
import type { Tokens } from './tokens.js';

declare module 'fastify' {
  interface FastifyRequest {
    /** Set by [authenticate] on authenticated routes. */
    userId: string;
  }
}

export const unauthorized = () =>
  new ApiProblem(401, 'unauthorized', 'Your session has expired. Please sign in again.');

/**
 * preHandler for authenticated routes: a valid `Authorization: Bearer` access
 * token whose account still exists (so a deleted account's tokens stop at once).
 */
export function authenticate(tokens: Tokens, db: Db) {
  return async (request: FastifyRequest): Promise<void> => {
    const header = request.headers.authorization ?? '';
    const token = header.startsWith('Bearer ') ? header.slice('Bearer '.length).trim() : '';
    const userId = token ? await tokens.verifyAccess(token) : null;
    if (!userId) throw unauthorized();
    const found = await db.query('select 1 from users where id = $1', [userId]);
    if (found.rowCount === 0) throw unauthorized();
    request.userId = userId;
  };
}
