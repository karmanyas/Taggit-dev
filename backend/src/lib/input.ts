import type { FastifyRequest } from 'fastify';
import { isEmail, normalizeEmail } from '../config.js';
import { ApiProblem, fieldProblem } from './problem.js';

/** The JSON body as an object, or a 400. */
export function bodyOf(request: FastifyRequest): Record<string, unknown> {
  const body = request.body;
  if (typeof body !== 'object' || body === null || Array.isArray(body)) {
    throw new ApiProblem(400, 'validation_failed', "The request couldn't be read.");
  }
  return body as Record<string, unknown>;
}

export function emailField(value: unknown): string {
  const email = typeof value === 'string' ? normalizeEmail(value) : '';
  if (!isEmail(email)) throw fieldProblem('email', 'Enter a valid email address.');
  return email;
}

export function codeField(value: unknown): string {
  const code = typeof value === 'string' ? value.trim() : '';
  if (!/^\d{6}$/.test(code)) throw fieldProblem('code', 'Enter the 6-digit code from the email.');
  return code;
}

const DEVICE_ID = /^([0-9A-F]{2}:){5}[0-9A-F]{2}$/;

/** A TAGGIT's Bluetooth address in canonical form: `AA:BB:CC:DD:EE:FF`. */
export function deviceIdField(value: unknown): string {
  if (typeof value !== 'string' || !DEVICE_ID.test(value)) {
    throw fieldProblem('id', "That isn't a TAGGIT code.", 'invalid_device_id');
  }
  return value;
}

export function nameField(value: unknown): string {
  const name = typeof value === 'string' ? value.trim() : '';
  if (name.length < 1 || name.length > 40) {
    throw fieldProblem('name', 'Give your TAGGIT a name of up to 40 characters.', 'invalid_name');
  }
  return name;
}

export function timestampField(field: string, value: unknown): Date {
  const time = typeof value === 'string' ? new Date(value) : new Date(Number.NaN);
  if (Number.isNaN(time.getTime())) {
    throw fieldProblem(field, `Send ${field} as an ISO 8601 date and time.`);
  }
  return time;
}

/** An optional number within [min, max]; null when absent. */
export function optionalNumberField(
  field: string,
  value: unknown,
  min: number,
  max: number,
): number | null {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'number' || !Number.isFinite(value) || value < min || value > max) {
    throw fieldProblem(field, `${field} must be a number from ${min} to ${max}.`);
  }
  return value;
}
