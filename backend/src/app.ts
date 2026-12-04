import Fastify, { type FastifyError, type FastifyServerOptions } from 'fastify';
import { accountRoutes } from './account/routes.js';
import { authenticate } from './auth/authenticate.js';
import { authRoutes } from './auth/routes.js';
import { Tokens } from './auth/tokens.js';
import type { Config } from './config.js';
import type { Db } from './db.js';
import { deviceRoutes } from './devices/routes.js';
import { ApiProblem, sendProblem } from './lib/problem.js';
import { RateLimiter } from './lib/rate-limiter.js';
import type { Mailer } from './mail/mailer.js';

export interface AppDeps {
  config: Config;
  db: Db;
  mailer: Mailer;
  logger?: FastifyServerOptions['logger'];
}

const TEN_MINUTES = 10 * 60 * 1000;

/** The API, ready to listen (or to `inject` requests into, in tests). */
export async function buildApp(deps: AppDeps) {
  const { config, db, mailer } = deps;
  const app = Fastify({
    logger: deps.logger ?? false,
    trustProxy: config.trustProxy,
    bodyLimit: 16 * 1024,
  });

  const tokens = new Tokens(db, config.jwtSecret);
  // Per client IP, on top of the per-email limits.
  const limiters = {
    request: new RateLimiter(10, TEN_MINUTES),
    verify: new RateLimiter(30, TEN_MINUTES),
  };
  const pruning = setInterval(() => {
    limiters.request.prune();
    limiters.verify.prune();
  }, TEN_MINUTES);
  pruning.unref();
  app.addHook('onClose', async () => clearInterval(pruning));

  app.decorateRequest('userId', '');

  // Some clients send `Content-Type: application/json` with an empty body
  // (a DELETE, say). Treat that as no body instead of malformed JSON.
  const parseJson = app.getDefaultJsonParser('error', 'error');
  app.removeContentTypeParser('application/json');
  app.addContentTypeParser('application/json', { parseAs: 'string' }, (request, body, done) => {
    const text = body.toString();
    if (text === '') {
      done(null, undefined);
      return;
    }
    parseJson(request, text, done);
  });

  app.setErrorHandler((error: FastifyError, request, reply) => {
    if (error instanceof ApiProblem) return sendProblem(reply, error);
    const status = error.statusCode;
    if (status !== undefined && status >= 400 && status < 500) {
      // Malformed JSON, wrong content type, body too large, ...
      return sendProblem(
        reply,
        new ApiProblem(status === 413 ? 413 : 400, 'validation_failed', "The request couldn't be read."),
      );
    }
    request.log.error({ err: error }, 'Unhandled error');
    return sendProblem(
      reply,
      new ApiProblem(500, 'internal_error', 'Something went wrong. Please try again.'),
    );
  });
  app.setNotFoundHandler((_request, reply) =>
    sendProblem(reply, new ApiProblem(404, 'not_found', 'Not found.')),
  );

  /** For load balancers and uptime checks. */
  app.get('/health', async () => {
    await db.query('select 1');
    return { status: 'ok' };
  });

  const auth = authenticate(tokens, db);
  await app.register(
    async (v1) => {
      authRoutes(v1, { config, db, mailer, tokens, limiters });
      accountRoutes(v1, { db, authenticate: auth });
      deviceRoutes(v1, { db, authenticate: auth });
    },
    { prefix: '/v1' },
  );

  return app;
}
