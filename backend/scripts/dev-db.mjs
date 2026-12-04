// Local development database: a private PostgreSQL server for this project,
// stored in backend/.pgdata and listening on 127.0.0.1:5433. It uses the
// PostgreSQL programs already installed on the computer, so it needs no
// password and no Docker. For development and tests only.
//
//   node scripts/dev-db.mjs start   (creates it on first run)
//   node scripts/dev-db.mjs stop
//
// Set PG_BIN to the folder with initdb/pg_ctl/psql if they aren't found.
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const PORT = process.env.DEV_DB_PORT ?? '5433';
const USER = 'taggit';
const DATABASES = ['taggit', 'taggit_test'];
const dataDir = fileURLToPath(new URL('../.pgdata', import.meta.url));

function binDir() {
  if (process.env.PG_BIN) return process.env.PG_BIN;
  if (process.platform === 'win32') {
    const root = 'C:\\Program Files\\PostgreSQL';
    if (existsSync(root)) {
      const versions = readdirSync(root)
        .filter((v) => existsSync(join(root, v, 'bin', 'pg_ctl.exe')))
        .sort((a, b) => Number(b) - Number(a));
      if (versions[0]) return join(root, versions[0], 'bin');
    }
  }
  return ''; // rely on PATH
}

const BIN = binDir();
const tool = (name) => (BIN ? join(BIN, name) : name);

function run(name, args, { quiet = false, detach = false } = {}) {
  const result = spawnSync(tool(name), args, {
    encoding: 'utf8',
    // The server started by `pg_ctl start` inherits our output handles; with
    // pipes, we'd wait for it to exit. Its output goes to server.log instead.
    stdio: detach ? 'ignore' : quiet ? 'pipe' : ['ignore', 'inherit', 'inherit'],
    windowsHide: true,
  });
  if (result.error) {
    console.error(`Couldn't run ${name}: ${result.error.message}. Set PG_BIN to PostgreSQL's bin folder.`);
    process.exit(1);
  }
  return result;
}

function isRunning() {
  return run('pg_ctl', ['-D', dataDir, 'status'], { quiet: true }).status === 0;
}

function start() {
  if (!existsSync(join(dataDir, 'PG_VERSION'))) {
    console.log(`Creating the development database in ${dataDir} ...`);
    const init = run('initdb', ['-D', dataDir, '-U', USER, '--auth=trust', '--encoding=UTF8', '--no-locale'], {
      quiet: true,
    });
    if (init.status !== 0) {
      console.error(init.stderr || init.stdout);
      process.exit(1);
    }
  }
  if (!isRunning()) {
    const started = run('pg_ctl', [
      '-D', dataDir,
      '-l', join(dataDir, 'server.log'),
      '-o', `-p ${PORT} -c listen_addresses=127.0.0.1`,
      '-w', 'start',
    ], { detach: true });
    if (started.status !== 0) {
      console.error(`The database didn't start. See ${join(dataDir, 'server.log')}`);
      process.exit(1);
    }
  }
  for (const db of DATABASES) {
    const exists = run('psql', ['-h', '127.0.0.1', '-p', PORT, '-U', USER, '-d', 'postgres', '-tAc',
      `select 1 from pg_database where datname = '${db}'`], { quiet: true });
    if (exists.stdout.trim() !== '1') {
      run('createdb', ['-h', '127.0.0.1', '-p', PORT, '-U', USER, db], { quiet: true });
    }
  }
  console.log(`Development database running: postgres://${USER}@127.0.0.1:${PORT}/taggit`);
}

function stop() {
  if (!isRunning()) {
    console.log('Development database is not running.');
    return;
  }
  run('pg_ctl', ['-D', dataDir, '-m', 'fast', '-w', 'stop'], { quiet: true });
  console.log('Development database stopped.');
}

const command = process.argv[2];
if (command === 'start') start();
else if (command === 'stop') stop();
else {
  console.error('Usage: node scripts/dev-db.mjs start|stop');
  process.exit(1);
}
