# SandyPaws Authentication and Authorization Audit

## Audit result

| Requirement | Status | Files / objects inspected | Fixes applied |
|---|---|---|---|
| Employee email/password login | Compliant | `backend/src/modules/auth/auth.routes.ts`, `Users`, `loginRateLimit.ts` | Argon2/legacy bcrypt verification, identical 401 for unknown/disabled/wrong password, rate limiting, no credential logging |
| Signed 15-minute JWT | Compliant | `backend/src/shared/auth/accessToken.ts`, `env.ts` | HS256, `sub`, `iss`, `aud`, `iat`, 900-second `exp`, shared environment key |
| Protected JWT authorization | Compliant | `backend/src/shared/middleware/auth.ts`, `requireRole`, payment route | Signature/issuer/audience/expiry verification and Accounts-role 403 enforcement |
| Refresh rotation and logout | Compliant | `auth.routes.ts`, `RefreshSessions`, frontend `httpClient.js`, `App.jsx` | Persisted SHA-256 refresh-session hash, 30-day expiry, transaction rotation/revocation, HttpOnly/SameSite cookie, logout |
| Frontend renewal | Compliant | `frontend/src/shared/httpClient.js` | Minute-13 timer, shared renewal promise, automatic retry after one renewal, access token remains memory-only |
| HTTPS policy | Compliant | `backend/src/app.ts`, `server.ts`, `.env.example` | Production rejects plain HTTP; optional local TLS listener via HTTPS cert/key environment variables |
| Response envelope | Compliant | `response.ts`, `errorHandler.ts`, all auth/routes | Success uses JSON object and `000`; failures use `""` for `responseData` and failure codes 101+ |
| MariaDB/MySQL compatibility | Compliant | MariaDB 10.4.32 live database, `mysql2/promise`, migration SQL | Named parameters, standard SQL, `UTC_TIMESTAMP`, transactions, refresh-session DDL |
| Accounts payment authorization | Compliant | `usp_ConfirmDownPayment`, confirm route, `PostBookings` | Accounts-only middleware; Operations receives 403 before procedure or SQL state change |

## Live database additions

- `Users.IsActive` is `TINYINT(1) NOT NULL DEFAULT 1`.
- `RefreshSessions` stores no raw refresh token. It stores a SHA-256 token hash, expiry, revoked state, and replacement hash.

Migration:

- `database/mysql/06_mysql_auth_refresh.sql`

## Live verification completed

- Login: passed
- JWT refresh rotation: passed
- Refresh `expires_in`: 900
- Refresh response: `Cache-Control: no-store`
- Logout revoked refresh: 401
- Disabled employee login: 401 with the same invalid-credential envelope
- Unknown/wrong password: identical 401 behavior
- Operations payment attempt: 403
- Down-payment state unchanged: 0 confirmed cases before and after
- Production plain HTTP: 426
- Backend tests: 15 passed
- Frontend tests: 10 passed

## HTTPS behavior

Development:

- HTTP listener is available on port 4000.
- Set `HTTPS_KEY_PATH` and `HTTPS_CERT_PATH`, then start the backend for a local HTTPS listener.

Production:

- Set `NODE_ENV=production`.
- Terminate TLS at a reverse proxy or use the HTTPS key/cert variables.
- Plain HTTP requests and requests without `req.secure` or `x-forwarded-proto=https` receive `426`.
- Set `TRUST_PROXY=true` when behind a trusted reverse proxy.
- Set `COOKIE_SECURE=true` in production.
