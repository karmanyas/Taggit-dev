import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import type { Db } from '../db.js';

export interface UserRow {
  id: string;
  email: string;
  display_name: string | null;
}

/** `User` in docs/api/openapi.yaml. */
export const toUserJson = (row: UserRow) => ({
  id: row.id,
  email: row.email,
  displayName: row.display_name,
  avatarUrl: null,
});

export function accountRoutes(
  app: FastifyInstance,
  deps: { db: Db; authenticate: preHandlerHookHandler },
) {
  const { db, authenticate } = deps;

  app.get('/me', { preHandler: authenticate }, async (request) => {
    const user = await db.query<UserRow>('select id, email, display_name from users where id = $1', [
      request.userId,
    ]);
    return toUserJson(user.rows[0]!);
  });

  /**
   * Deletes the account with its TAGGITs, stored locations and sessions
   * (App Store guideline 5.1.1(v)). Its TAGGITs are free to register again.
   */
  app.delete('/me', { preHandler: authenticate }, async (request, reply) => {
    const deleted = await db.query<{ email: string }>(
      'delete from users where id = $1 returning email',
      [request.userId],
    );
    const email = deleted.rows[0]?.email;
    if (email) {
      await db.query('delete from otp_codes where email = $1', [email]);
      await db.query('delete from otp_requests where email = $1', [email]);
    }
    return reply.status(204).send();
  });
}
