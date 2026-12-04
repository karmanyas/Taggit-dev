import { buildApp } from './app.js';
import { ConfigError, loadConfig } from './config.js';
import { createDb, deleteExpired, migrate } from './db.js';
import { createMailer } from './mail/mailer.js';

let config;
try {
  config = loadConfig();
} catch (error) {
  if (!(error instanceof ConfigError)) throw error;
  console.error(error.message);
  process.exit(1);
}

const db = createDb(config.databaseUrl);
const applied = await migrate(db);
const mailer = createMailer(config.mail);
const app = await buildApp({
  config,
  db,
  mailer,
  logger: {
    level: config.production ? 'info' : 'debug',
    // Never log credentials or sign-in material.
    redact: ['req.headers.authorization'],
  },
});

if (applied.length > 0) app.log.info({ applied }, 'Database migrated');

if (config.mail.transport === 'smtp') {
  mailer
    .verify()
    .then(() => app.log.info(`Email: signed in to ${config.mail.smtp.host} as ${config.mail.smtp.username}`))
    .catch((error: unknown) =>
      app.log.error(
        { err: error },
        `Email: can't sign in to ${config.mail.smtp.host}. Sign-in codes won't be delivered. Check SMTP_USERNAME and SMTP_PASSWORD (a Google App Password for Gmail).`,
      ),
    );
} else {
  app.log.warn('Email: MAIL_TRANSPORT=log, so sign-in codes are printed here instead of emailed.');
}

const cleanup = setInterval(() => {
  deleteExpired(db).catch((error: unknown) => app.log.error({ err: error }, 'Cleanup failed'));
}, 60 * 60 * 1000);
cleanup.unref();

async function shutdown(signal: string) {
  app.log.info(`${signal}: shutting down`);
  clearInterval(cleanup);
  await app.close();
  mailer.close();
  await db.end();
  process.exit(0);
}
process.once('SIGINT', () => void shutdown('SIGINT'));
process.once('SIGTERM', () => void shutdown('SIGTERM'));

await app.listen({ host: config.host, port: config.port });
