/** The test database: the local development server's `taggit_test`, unless overridden. */
export const TEST_DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? 'postgres://taggit@127.0.0.1:5433/taggit_test';
