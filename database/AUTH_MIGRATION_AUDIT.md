# SandyPaws Authentication and Authorization Audit

**Updated:** 2026-12-08

**Status:** Aligned for single-process QA handover; process-local session state is intentional.

## Current behavior

- Login remains `POST /api/v1/auth/login` with `{ "email": "...", "password": "..." }`.
- Login issues an HS256 access JWT with a unique `jti` and a 900-second expiry, plus an opaque refresh cookie.
- The backend keeps SHA-256 digests of the latest access and refresh tokens in process memory, keyed by user ID. No access or refresh token is stored in a database table.
- Refresh validates the current in-memory refresh token, its 30-day expiry, and the user's `IsActive` flag; it rotates both tokens and returns the same access-token fields as login.
- Logout invalidates the current in-memory token state when given the current access token or refresh cookie, then clears the cookie.
- `requireAuth` rejects missing/malformed Bearer headers, invalid signatures/issuer/audience, expired JWTs, stale tokens, and inactive/missing users. It runs before protected business routes and rechecks the token is still current after the active-user query.
- The refresh cookie is `HttpOnly`, `SameSite=Strict`, scoped to `/api/v1/auth`, and `Secure` in production.
- Refresh continues to be scheduled by the frontend two minutes before access-token expiry (about minute 13); one shared renewal promise and one retry remain in place.

## Database migration

- `Users.IsActive` remains part of the schema.
- `database/mysql/06_mysql_users_active.sql` adds that column idempotently for existing installations and drops the former `RefreshSessions` table if present.
- Runtime code has no query or dependency on `RefreshSessions`.

## Route protection

- Public: `GET /api/health`, `POST /api/v1/auth/login`.
- Cookie-protected: `POST /api/v1/auth/refresh`.
- Logout: `POST /api/v1/auth/logout` remains idempotent and accepts the current Bearer token and/or refresh cookie to invalidate the process-local session.
- Protected: `/api/v1/auth/me`, `/api/v1/dashboard`, all `/api/v1/prebookings` routes, and all `/api/v1/postbookings` routes. Protected routes use `requireAuth`; down-payment confirmation additionally requires the Accounts role.

## Verification

- Backend build and test suite pass. API tests cover email/password login, 900-second response expiry, missing and malformed Bearer headers, invalid issuer, expired and tampered JWTs, latest-token invalidation after a second login and refresh, refresh-token replay rejection, logout invalidation, and account deactivation.
- The lifecycle integration test uses a mocked Users query and verifies no SQL statement references a refresh-token table.
- Live production behavior was not exercised as part of this source change. Apply the updated migration on the target database to drop an existing table.

## Operational limitation

The in-memory token registry is process-local and is cleared by a backend restart. Users must sign in again after restart, and a deployment with multiple Node.js workers/instances must keep a user's requests on the same process. No distributed or database-backed token store is included.
