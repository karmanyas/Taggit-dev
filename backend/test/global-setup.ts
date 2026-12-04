import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createDb, migrate } from '../src/db.js';
import { TEST_DATABASE_URL } from './database-url.js';

/** Starts the local development database (unless TEST_DATABASE_URL points elsewhere) and migrates. */
export default async function setup() {
  if (!process.env.TEST_DATABASE_URL) {
    const script = fileURLToPath(new URL('../scripts/dev-db.mjs', import.meta.url));
    const started = spawnSync(process.execPath, [script, 'start'], { stdio: 'inherit' });
    if (started.status !== 0) throw new Error('Could not start the development database');
  }
  const db = createDb(TEST_DATABASE_URL);
  try {
    await migrate(db);
  } finally {
    await db.end();
  }
}
