-- Accounts are created on the first successful sign-in.
create table users (
  id text primary key,
  email text not null unique,
  display_name text,
  created_at timestamptz not null default now(),
  last_sign_in_at timestamptz not null default now()
);

-- At most one live sign-in code per email: a new request replaces it.
-- Only an HMAC of the code is stored, never the code itself.
create table otp_codes (
  email text primary key,
  code_hash bytea not null,
  attempts integer not null default 0,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

-- Code requests that sent an email, for the per-email rate limit.
create table otp_requests (
  id bigint generated always as identity primary key,
  email text not null,
  requested_at timestamptz not null default now()
);
create index otp_requests_email_time on otp_requests (email, requested_at);

-- Refresh tokens are single use. Each sign-in starts a family; reusing a
-- spent token revokes the whole family. Stored as SHA-256 hashes.
create table refresh_tokens (
  id uuid primary key,
  user_id text not null references users (id) on delete cascade,
  family_id uuid not null,
  token_hash bytea not null unique,
  expires_at timestamptz not null,
  used_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create index refresh_tokens_family on refresh_tokens (family_id);
create index refresh_tokens_user on refresh_tokens (user_id);

-- A TAGGIT belongs to at most one account, so its address is the key.
create table devices (
  id text primary key check (id ~ '^([0-9A-F]{2}:){5}[0-9A-F]{2}$'),
  user_id text not null references users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  added_at timestamptz not null default now(),
  last_seen_at timestamptz,
  last_latitude double precision check (last_latitude between -90 and 90),
  last_longitude double precision check (last_longitude between -180 and 180)
);
create index devices_user on devices (user_id, added_at);
