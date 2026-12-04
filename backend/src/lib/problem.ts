import { STATUS_CODES } from 'node:http';
import type { FastifyReply } from 'fastify';

/** The `code` values in docs/api/openapi.yaml (Problem.code). The app branches on these. */
export type ProblemCode =
  | 'validation_failed'
  | 'rate_limited'
  | 'invalid_code'
  | 'code_expired'
  | 'too_many_attempts'
  | 'invalid_refresh_token'
  | 'unauthorized'
  | 'invalid_device_id'
  | 'invalid_name'
  | 'device_already_registered'
  | 'device_registered_to_another_account'
  | 'device_not_found'
  | 'email_unavailable'
  | 'not_found'
  | 'internal_error';

/**
 * An error the client should see, as RFC 9457 Problem Details. `detail` is
 * shown to the user by the app, so it must be plain and safe.
 */
export class ApiProblem extends Error {
  constructor(
    readonly status: number,
    readonly code: ProblemCode,
    readonly detail: string,
    readonly extra: { errors?: Record<string, string>; retryAfterSeconds?: number } = {},
  ) {
    super(detail);
  }

  toJSON() {
    return {
      type: 'about:blank',
      title: STATUS_CODES[this.status] ?? 'Error',
      status: this.status,
      code: this.code,
      detail: this.detail,
      ...(this.extra.errors ? { errors: this.extra.errors } : {}),
    };
  }
}

/** A 400 about one request field. */
export const fieldProblem = (
  field: string,
  message: string,
  code: ProblemCode = 'validation_failed',
) => new ApiProblem(400, code, message, { errors: { [field]: message } });

export function sendProblem(reply: FastifyReply, problem: ApiProblem) {
  if (problem.extra.retryAfterSeconds !== undefined) {
    reply.header('Retry-After', String(problem.extra.retryAfterSeconds));
  }
  if (problem.status === 401) reply.header('WWW-Authenticate', 'Bearer');
  return reply
    .status(problem.status)
    .type('application/problem+json')
    .send(JSON.stringify(problem.toJSON()));
}
