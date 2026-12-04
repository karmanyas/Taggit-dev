// Builds the API image, pushes it to Amazon ECR and deploys it to the
// Lightsail container service. Run from backend/ with Docker running:
//
//   $env:AWS_PROFILE = "SAP"; npm run deploy
//
// Settings and secrets come from AWS Systems Manager Parameter Store under
// /Taggit/ (see README "Hosting on AWS"). Nothing secret is printed.
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const REGION = process.env.AWS_REGION ?? 'ap-south-1';
const SERVICE = 'taggit';
const REPOSITORY = 'taggit';
const DATABASE = 'Taggit-db';
const PARAMETERS = '/Taggit/';
const backendDir = fileURLToPath(new URL('..', import.meta.url));

const aws = (...args) =>
  JSON.parse(execFileSync('aws', [...args, '--region', REGION, '--output', 'json'], { encoding: 'utf8' }) || 'null');

function run(command, args, options = {}) {
  const result = spawnSync(command, args, { stdio: 'inherit', ...options });
  if (result.status !== 0) {
    console.error(`\n${command} ${args[0]} failed.`);
    process.exit(1);
  }
}

const step = (text) => console.log(`\n== ${text}`);

// 1. Settings from Parameter Store.
step(`Reading settings from Parameter Store (${PARAMETERS})`);
const settings = {};
let next;
do {
  const page = aws('ssm', 'get-parameters-by-path', '--path', PARAMETERS, '--with-decryption',
    ...(next ? ['--next-token', next] : []));
  for (const p of page.Parameters) settings[p.Name.slice(PARAMETERS.length)] = p.Value;
  next = page.NextToken;
} while (next);
const required = ['DB_PASSWORD', 'JWT_SECRET', 'OTP_SECRET', 'MAIL_FROM', 'SMTP_HOST', 'SMTP_PORT', 'SMTP_USERNAME', 'SMTP_PASSWORD'];
const missing = required.filter((name) => !settings[name]);
if (missing.length > 0) {
  console.error(`Missing in Parameter Store: ${missing.map((m) => PARAMETERS + m).join(', ')}`);
  process.exit(1);
}

// 2. Where the database is.
const db = aws('lightsail', 'get-relational-database', '--relational-database-name', DATABASE).relationalDatabase;
if (db.state !== 'available') {
  console.error(`Database ${DATABASE} is "${db.state}", not available yet. Try again in a few minutes.`);
  process.exit(1);
}
const databaseUrl =
  `postgres://${encodeURIComponent(db.masterUsername)}:${encodeURIComponent(settings.DB_PASSWORD)}` +
  `@${db.masterEndpoint.address}:${db.masterEndpoint.port}/${db.masterDatabaseName}` +
  '?sslmode=verify-full&sslrootcert=/app/certs/rds-global-bundle.pem';

// 3. Build and push the image.
const account = aws('sts', 'get-caller-identity').Account;
const registry = `${account}.dkr.ecr.${REGION}.amazonaws.com`;
const tag = new Date().toISOString().replace(/[-:]/g, '').replace('T', '-').slice(0, 15);
const image = `${registry}/${REPOSITORY}:${tag}`;

step(`Building ${image}`);
run('docker', ['build', '--platform', 'linux/amd64', '-t', image, backendDir]);

step('Pushing it to Amazon ECR');
const password = execFileSync('aws', ['ecr', 'get-login-password', '--region', REGION], { encoding: 'utf8' });
run('docker', ['login', '--username', 'AWS', '--password-stdin', registry], { input: password, stdio: ['pipe', 'inherit', 'inherit'] });
run('docker', ['push', image]);

// 4. Let the container service pull from the private repository (idempotent).
const service = aws('lightsail', 'get-container-services', '--service-name', SERVICE).containerServices[0];
const principal = service.privateRegistryAccess?.ecrImagePullerRole?.principalArn;
if (!principal) {
  console.error('The container service has no ECR image puller role yet; is it still being created?');
  process.exit(1);
}
const policy = {
  Version: '2012-10-17',
  Statement: [{
    Sid: 'LightsailContainerServicePull',
    Effect: 'Allow',
    Principal: { AWS: principal },
    Action: ['ecr:BatchGetImage', 'ecr:GetDownloadUrlForLayer'],
  }],
};

// 5. Deploy. The definition holds secrets, so it goes through a private temp
//    file that is deleted straight after.
const env = {
  NODE_ENV: 'production',
  HOST: '0.0.0.0',
  PORT: '8080',
  TRUST_PROXY: 'true',
  DATABASE_URL: databaseUrl,
  JWT_SECRET: settings.JWT_SECRET,
  OTP_SECRET: settings.OTP_SECRET,
  MAIL_TRANSPORT: 'smtp',
  MAIL_FROM: settings.MAIL_FROM,
  SMTP_HOST: settings.SMTP_HOST,
  SMTP_PORT: settings.SMTP_PORT,
  SMTP_USERNAME: settings.SMTP_USERNAME,
  SMTP_PASSWORD: settings.SMTP_PASSWORD,
  ...(settings.TEST_ACCOUNTS ? { TEST_ACCOUNTS: settings.TEST_ACCOUNTS } : {}),
};
const deployment = {
  serviceName: SERVICE,
  containers: {
    api: { image, environment: env, ports: { 8080: 'HTTP' } },
  },
  publicEndpoint: {
    containerName: 'api',
    containerPort: 8080,
    healthCheck: {
      path: '/health',
      intervalSeconds: 10,
      timeoutSeconds: 5,
      healthyThreshold: 2,
      unhealthyThreshold: 3,
      successCodes: '200',
    },
  },
};

const dir = mkdtempSync(join(tmpdir(), 'taggit-deploy-'));
try {
  const policyFile = join(dir, 'policy.json');
  writeFileSync(policyFile, JSON.stringify(policy));
  aws('ecr', 'set-repository-policy', '--repository-name', REPOSITORY, '--policy-text', `file://${policyFile}`);

  step(`Deploying to Lightsail service "${SERVICE}"`);
  const file = join(dir, 'deployment.json');
  writeFileSync(file, JSON.stringify(deployment), { mode: 0o600 });
  aws('lightsail', 'create-container-service-deployment', '--cli-input-json', `file://${file}`);
} finally {
  rmSync(dir, { recursive: true, force: true });
}

// 6. Wait for it.
process.stdout.write('Waiting for the new version to go live ');
const isOurs = (d) => d?.containers?.api?.image?.endsWith(`:${tag}`) === true;
for (let i = 0; i < 90; i++) {
  await new Promise((resolve) => setTimeout(resolve, 10_000));
  const current = aws('lightsail', 'get-container-services', '--service-name', SERVICE).containerServices[0];
  const pending = current.nextDeployment;
  const live = current.currentDeployment;
  if (pending?.state === 'FAILED' || (isOurs(live) && live.state === 'FAILED')) break;
  if (isOurs(live) && live.state === 'ACTIVE' && !pending) {
    console.log(`\nLive: ${current.url}  (image ${tag})`);
    console.log(`Health: ${current.url}health`);
    process.exit(0);
  }
  // Lightsail drops a failed new version and keeps the old one running.
  if (!pending && live && !isOurs(live) && i > 2) break;
  process.stdout.write('.');
}
console.error('\nThe deployment did not become active. Check the logs:');
console.error(`  aws lightsail get-container-log --region ${REGION} --service-name ${SERVICE} --container-name api`);
process.exit(1);
