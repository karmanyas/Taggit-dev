import { describe, expect, it } from 'vitest';
import { signIn, useTestApp, type SignedIn } from './helpers.js';

const BAG = 'DC:0D:30:32:71:50';
const KEYS = 'E1:FB:F8:CA:8F:82';
const path = (id: string) => `/v1/devices/${encodeURIComponent(id)}`;

describe('authentication', () => {
  const t = useTestApp();

  it('every account and device endpoint needs an access token', async () => {
    for (const [method, url] of [
      ['GET', '/v1/me'],
      ['DELETE', '/v1/me'],
      ['GET', '/v1/devices'],
      ['POST', '/v1/devices'],
      ['PATCH', path(BAG)],
      ['DELETE', path(BAG)],
      ['PUT', `${path(BAG)}/last-seen`],
    ] as const) {
      const response = await t.app.inject({ method, url, payload: {} });
      expect(response.statusCode, `${method} ${url}`).toBe(401);
      expect(response.json().code).toBe('unauthorized');
      expect(response.headers['content-type']).toContain('application/problem+json');
    }
  });

  it('a forged token is refused', async () => {
    const response = await t.app.inject({
      url: '/v1/me',
      headers: { authorization: 'Bearer eyJhbGciOiJIUzI1NiJ9.e30.x' },
    });
    expect(response.statusCode).toBe(401);
  });

  it('unknown paths are Problem Details too', async () => {
    const response = await t.app.inject({ url: '/v1/nope' });
    expect(response.statusCode).toBe(404);
    expect(response.json().code).toBe('not_found');
  });
});

describe('account', () => {
  const t = useTestApp();

  it('GET /me is the signed-in user', async () => {
    const jane = await signIn(t, 'jane@example.com');
    const me = await t.app.inject({ url: '/v1/me', headers: jane.auth });
    expect(me.json()).toEqual({
      id: jane.user.id,
      email: 'jane@example.com',
      displayName: null,
      avatarUrl: null,
    });
  });

  it('DELETE /me removes the account, its sessions and frees its TAGGITs', async () => {
    const jane = await signIn(t, 'jane@example.com');
    await t.app.inject({ method: 'POST', url: '/v1/devices', headers: jane.auth, payload: { id: BAG, name: 'Bag' } });

    const deleted = await t.app.inject({ method: 'DELETE', url: '/v1/me', headers: jane.auth });
    expect(deleted.statusCode).toBe(204);

    expect((await t.app.inject({ url: '/v1/me', headers: jane.auth })).statusCode).toBe(401);
    const refreshed = await t.app.inject({
      method: 'POST',
      url: '/v1/auth/token/refresh',
      payload: { refreshToken: jane.refreshToken },
    });
    expect(refreshed.statusCode).toBe(401);

    const bob = await signIn(t, 'bob@example.com');
    const claimed = await t.app.inject({ method: 'POST', url: '/v1/devices', headers: bob.auth, payload: { id: BAG, name: 'Mine now' } });
    expect(claimed.statusCode).toBe(201);
  });
});

describe('devices', () => {
  const t = useTestApp();

  const register = (user: SignedIn, id: string, name = 'Bag') =>
    t.app.inject({ method: 'POST', url: '/v1/devices', headers: user.auth, payload: { id, name } });
  const list = async (user: SignedIn) =>
    (await t.app.inject({ url: '/v1/devices', headers: user.auth })).json().items;
  const report = (user: SignedIn, id: string, body: object) =>
    t.app.inject({ method: 'PUT', url: `${path(id)}/last-seen`, headers: user.auth, payload: body });

  it('registers a TAGGIT and lists it', async () => {
    const jane = await signIn(t, 'jane@example.com');

    const created = await register(jane, BAG, '  Laptop bag ');
    expect(created.statusCode).toBe(201);
    expect(created.json()).toMatchObject({
      id: BAG,
      name: 'Laptop bag',
      lastSeenAt: null,
      lastLatitude: null,
      lastLongitude: null,
    });
    expect(Date.parse(created.json().addedAt)).not.toBeNaN();

    await register(jane, KEYS, 'Keys');
    expect((await list(jane)).map((d: { name: string }) => d.name)).toEqual(['Laptop bag', 'Keys']);
  });

  it('a TAGGIT belongs to one account', async () => {
    const jane = await signIn(t, 'jane@example.com');
    const bob = await signIn(t, 'bob@example.com');
    await register(jane, BAG);

    const twice = await register(jane, BAG);
    expect(twice.statusCode).toBe(409);
    expect(twice.json().code).toBe('device_already_registered');

    const other = await register(bob, BAG);
    expect(other.statusCode).toBe(409);
    expect(other.json().code).toBe('device_registered_to_another_account');
    expect(await list(bob)).toEqual([]);
  });

  it('rejects ids that are not canonical addresses, and bad names', async () => {
    const jane = await signIn(t, 'jane@example.com');
    for (const id of ['dc:0d:30:32:71:50', 'DC0D30327150', 'DC:0D:30:32:71', 42]) {
      const response = await register(jane, id as string);
      expect(response.statusCode, String(id)).toBe(400);
      expect(response.json().code).toBe('invalid_device_id');
    }
    for (const name of ['', '   ', 'x'.repeat(41)]) {
      expect((await register(jane, BAG, name)).json().code).toBe('invalid_name');
    }
  });

  it('renames, and 404s for TAGGITs not in the list', async () => {
    const jane = await signIn(t, 'jane@example.com');
    const bob = await signIn(t, 'bob@example.com');
    await register(jane, BAG);

    const renamed = await t.app.inject({ method: 'PATCH', url: path(BAG), headers: jane.auth, payload: { name: 'Backpack' } });
    expect(renamed.statusCode).toBe(200);
    expect(renamed.json().name).toBe('Backpack');

    const notHis = await t.app.inject({ method: 'PATCH', url: path(BAG), headers: bob.auth, payload: { name: 'Mine' } });
    expect(notHis.statusCode).toBe(404);
    expect(notHis.json().code).toBe('device_not_found');
  });

  it('accepts a DELETE with a JSON content type and no body', async () => {
    const jane = await signIn(t, 'jane@example.com');
    await register(jane, BAG);

    const response = await t.app.inject({
      method: 'DELETE',
      url: path(BAG),
      headers: { ...jane.auth, 'content-type': 'application/json' },
    });
    expect(response.statusCode).toBe(204);
  });

  it('malformed JSON is validation_failed', async () => {
    const jane = await signIn(t, 'jane@example.com');
    const response = await t.app.inject({
      method: 'POST',
      url: '/v1/devices',
      headers: { ...jane.auth, 'content-type': 'application/json' },
      payload: '{"id":',
    });
    expect(response.statusCode).toBe(400);
    expect(response.json().code).toBe('validation_failed');
  });

  it('removing frees the TAGGIT; removing again is 404', async () => {
    const jane = await signIn(t, 'jane@example.com');
    const bob = await signIn(t, 'bob@example.com');
    await register(jane, BAG);

    expect((await t.app.inject({ method: 'DELETE', url: path(BAG), headers: jane.auth })).statusCode).toBe(204);
    expect(await list(jane)).toEqual([]);
    expect((await t.app.inject({ method: 'DELETE', url: path(BAG), headers: jane.auth })).statusCode).toBe(404);
    expect((await register(bob, BAG)).statusCode).toBe(201);
  });

  it('keeps the newest last-seen report and ignores older ones', async () => {
    const jane = await signIn(t, 'jane@example.com');
    await register(jane, BAG);

    const newer = await report(jane, BAG, { seenAt: '2026-11-30T10:00:00Z', latitude: 17.44, longitude: 78.35 });
    expect(newer.statusCode).toBe(204);
    const older = await report(jane, BAG, { seenAt: '2026-11-30T09:00:00Z', latitude: 1, longitude: 1 });
    expect(older.statusCode).toBe(204);

    expect((await list(jane))[0]).toMatchObject({
      lastSeenAt: '2026-11-30T10:00:00.000Z',
      lastLatitude: 17.44,
      lastLongitude: 78.35,
    });

    // Without a location: newer time, location kept.
    await report(jane, BAG, { seenAt: '2026-11-30T11:00:00Z' });
    expect((await list(jane))[0]).toMatchObject({ lastSeenAt: '2026-11-30T11:00:00.000Z', lastLatitude: 17.44 });
  });

  it('a last-seen time in the future counts as now', async () => {
    const jane = await signIn(t, 'jane@example.com');
    await register(jane, BAG);

    await report(jane, BAG, { seenAt: '2099-01-01T00:00:00Z' });
    const lastSeen = Date.parse((await list(jane))[0].lastSeenAt);
    expect(Math.abs(lastSeen - Date.now())).toBeLessThan(60_000);
  });

  it('validates last-seen reports', async () => {
    const jane = await signIn(t, 'jane@example.com');
    await register(jane, BAG);

    expect((await report(jane, BAG, { seenAt: 'yesterday' })).statusCode).toBe(400);
    expect((await report(jane, BAG, { seenAt: '2026-11-30T10:00:00Z', latitude: 91, longitude: 0 })).statusCode).toBe(400);
    expect((await report(jane, BAG, { seenAt: '2026-11-30T10:00:00Z', latitude: 10 })).statusCode).toBe(400);
    expect((await report(jane, KEYS, { seenAt: '2026-11-30T10:00:00Z' })).json().code).toBe('device_not_found');
  });
});
