import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import type { Db } from '../db.js';
import {
  bodyOf,
  deviceIdField,
  nameField,
  optionalNumberField,
  timestampField,
} from '../lib/input.js';
import { ApiProblem, fieldProblem } from '../lib/problem.js';

interface DeviceRow {
  id: string;
  name: string;
  added_at: Date;
  last_seen_at: Date | null;
  last_latitude: number | null;
  last_longitude: number | null;
}

/** `Device` in docs/api/openapi.yaml. */
const toDeviceJson = (row: DeviceRow) => ({
  id: row.id,
  name: row.name,
  addedAt: row.added_at.toISOString(),
  lastSeenAt: row.last_seen_at?.toISOString() ?? null,
  lastLatitude: row.last_latitude,
  lastLongitude: row.last_longitude,
});

const COLUMNS = 'id, name, added_at, last_seen_at, last_latitude, last_longitude';

const deviceNotFound = () =>
  new ApiProblem(404, 'device_not_found', "This TAGGIT isn't in your list.");

type DeviceParams = { Params: { deviceId: string } };

export function deviceRoutes(
  app: FastifyInstance,
  deps: { db: Db; authenticate: preHandlerHookHandler },
) {
  const { db, authenticate } = deps;
  const auth = { preHandler: authenticate };

  app.get('/devices', auth, async (request) => {
    const devices = await db.query<DeviceRow>(
      `select ${COLUMNS} from devices where user_id = $1 order by added_at, id`,
      [request.userId],
    );
    return { items: devices.rows.map(toDeviceJson) };
  });

  app.post('/devices', auth, async (request, reply) => {
    const body = bodyOf(request);
    const id = deviceIdField(body.id);
    const name = nameField(body.name);
    const inserted = await db.query<DeviceRow>(
      `insert into devices (id, user_id, name) values ($1, $2, $3)
       on conflict (id) do nothing
       returning ${COLUMNS}`,
      [id, request.userId, name],
    );
    if (inserted.rows[0]) return reply.status(201).send(toDeviceJson(inserted.rows[0]));

    const owner = await db.query<{ user_id: string }>('select user_id from devices where id = $1', [
      id,
    ]);
    if (owner.rows[0]?.user_id === request.userId) {
      throw new ApiProblem(409, 'device_already_registered', 'This TAGGIT is already in your list.');
    }
    throw new ApiProblem(
      409,
      'device_registered_to_another_account',
      'This TAGGIT is registered to another account.',
    );
  });

  app.patch<DeviceParams>('/devices/:deviceId', auth, async (request) => {
    const id = deviceIdField(request.params.deviceId);
    const name = nameField(bodyOf(request).name);
    const updated = await db.query<DeviceRow>(
      `update devices set name = $3 where id = $1 and user_id = $2 returning ${COLUMNS}`,
      [id, request.userId, name],
    );
    if (!updated.rows[0]) throw deviceNotFound();
    return toDeviceJson(updated.rows[0]);
  });

  /** Unregisters it, which frees it to be registered by anyone. */
  app.delete<DeviceParams>('/devices/:deviceId', auth, async (request, reply) => {
    const id = deviceIdField(request.params.deviceId);
    const deleted = await db.query('delete from devices where id = $1 and user_id = $2', [
      id,
      request.userId,
    ]);
    if (deleted.rowCount === 0) throw deviceNotFound();
    return reply.status(204).send();
  });

  /**
   * Keeps the newest report; older ones (reports can arrive out of order) are
   * accepted and ignored. A time in the future (wrong phone clock) counts as
   * now, so it can't freeze the TAGGIT's last-seen time.
   */
  app.put<DeviceParams>('/devices/:deviceId/last-seen', auth, async (request, reply) => {
    const id = deviceIdField(request.params.deviceId);
    const body = bodyOf(request);
    const seenAt = timestampField('seenAt', body.seenAt);
    const latitude = optionalNumberField('latitude', body.latitude, -90, 90);
    const longitude = optionalNumberField('longitude', body.longitude, -180, 180);
    if ((latitude === null) !== (longitude === null)) {
      throw fieldProblem('longitude', 'Send latitude and longitude together.');
    }
    const updated = await db.query(
      `update devices
       set last_seen_at = least($3::timestamptz, now()),
           last_latitude = coalesce($4, last_latitude),
           last_longitude = coalesce($5, last_longitude)
       where id = $1 and user_id = $2
         and (last_seen_at is null or last_seen_at < least($3::timestamptz, now()))`,
      [id, request.userId, seenAt, latitude, longitude],
    );
    if (updated.rowCount === 0) {
      const exists = await db.query('select 1 from devices where id = $1 and user_id = $2', [
        id,
        request.userId,
      ]);
      if (exists.rowCount === 0) throw deviceNotFound();
    }
    return reply.status(204).send();
  });
}
