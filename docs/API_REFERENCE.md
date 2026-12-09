# SandyPaws CRM API Reference

## Base URL and HTTPS

- Local HTTP: `http://127.0.0.1:4000` when the backend runs with `NODE_ENV=development`.
- Local HTTPS alternative: set `HTTPS_KEY_PATH` and `HTTPS_CERT_PATH`, then start the Node.js server.
- Production: `https://galactic-darkseagreen-hamster-94.hostingersite.com`
- Set `base_url` in the Postman Local or Production environment.
- In `NODE_ENV=production`, `app.ts` rejects plain HTTP, including local HTTP, with HTTP 426. For local testing, use development mode or configure and use local HTTPS.
- If TLS is terminated at a trusted reverse proxy, set `TRUST_PROXY=true` and ensure `x-forwarded-proto=https` is supplied.
- Login and refresh responses use `Cache-Control: no-store`.

## Standard response envelope

Success:

```json
{
  "status": "success",
  "responseCode": "000",
  "responseData": {},
  "responseMessage": "Request completed successfully"
}
```

Failure:

```json
{
  "status": "failed",
  "responseCode": "102",
  "responseData": "",
  "responseMessage": "Authentication required"
}
```

Failure response codes begin at `101`. HTTP status codes remain authoritative.

| HTTP status | Meaning |
|---|---|
| 400 | `101` malformed JSON |
| 401 | `102` authentication/refresh/session failure |
| 403 | `103` insufficient role permission |
| 404 | `104` route/resource not found |
| 409 | `105` state conflict |
| 422 | `106` validation failure |
| 429 | `107` login rate limit |
| 426 | `108` HTTPS required |
| 413 | `109` request body too large |
| 500 | `199` unexpected server error |

## Authentication headers

Protected requests require:

```http
Authorization: Bearer <access_token>
```

The access JWT is kept in frontend memory, not durable application storage.

## JWT

Access JWTs use HS256 and contain:

- `sub`: employee ID
- `iss`: `JWT_ISSUER`, default `sandypaws-crm`
- `aud`: `JWT_AUDIENCE`, default `sandypaws-crm-api`
- `jti`: unique random token ID
- `iat`: issue time
- `exp`: exactly 900 seconds after issue

`JWT_SECRET` must be the same 32-byte base64 key across Node.js instances. It is never returned to clients.
The backend keeps SHA-256 digests of the latest access token and refresh token in process memory, keyed by user ID. `requireAuth` compares each protected request with the current access-token digest and checks that the user is active.

## Refresh session cookie

Login and refresh set a refresh token cookie named `refresh_token`:

- `HttpOnly`
- `Secure` in production
- `SameSite=Strict`
- Path: `/api/v1/auth`

The refresh token is opaque and random. Only its SHA-256 digest is kept in process memory; no access or refresh token is stored in a database table. Refresh rotates both tokens and invalidates the previous access and refresh tokens. Logging in again for the same user replaces that user's current token state.

This state is process-local: a backend restart clears sessions and requires users to sign in again. The deployment must route a user's requests to the same backend process for this in-memory state to be available.

## Authentication endpoints

### Login

`POST /api/v1/auth/login` — public

```json
{
  "email": "employee@example.com",
  "password": "<password>"
}
```

Active Accounts or Operations employees receive `200`:

```json
{
  "status": "success",
  "responseCode": "000",
  "responseMessage": "Signed in successfully",
  "responseData": {
    "access_token": "<JWT>",
    "token_type": "Bearer",
    "expires_in": 900,
    "user": {
      "userId": 1,
      "email": "employee@example.com",
      "role": "Accounts",
      "name": "Employee Name"
    }
  }
}
```

Unknown email, incorrect password, and disabled/inactive employee return the identical `401`:

```json
{
  "status": "failed",
  "responseCode": "102",
  "responseData": "",
  "responseMessage": "Invalid email or password"
}
```

Login is limited to five attempts per client IP in a 15-minute window. Rate-limit failure is `429` with `responseCode: "107"`. Password values are never included in logs.

### Current employee

`GET /api/v1/auth/me` — authenticated

Success `responseData`:

```json
{
  "user": {
    "userId": 1,
    "email": "employee@example.com",
    "role": "Accounts",
    "name": "Employee Name"
  }
}
```

Missing, invalid, or expired access JWT: `401`, `responseCode: "102"`, `responseData: ""`.

### Refresh access token

`POST /api/v1/auth/refresh` — refresh cookie required

The browser/Postman cookie jar supplies the HttpOnly refresh cookie. The server:

1. validates the current refresh token and its in-memory expiry, then checks the employee's active status;
2. replaces the current refresh-token digest and latest access-token digest in memory;
3. returns a new 900-second access JWT.

Success returns `200`, `Cache-Control: no-store`, and the same access-token fields as login.

Missing, expired, superseded, or disabled-user refresh returns `401`, `responseCode: "102"`, `responseData: ""`.

Concurrent refresh requests share one frontend renewal attempt. A successful rotation invalidates the previous refresh token and access token. Replaying a superseded refresh token returns 401.

### Logout

`POST /api/v1/auth/logout` — current Bearer token and/or refresh cookie optional

Success `200`, with `responseData: {}`. The server invalidates the current in-memory token state when a current access token or refresh cookie is supplied, then clears the cookie. The logged-out access token is immediately rejected; refresh after logout returns `401`.

## Role-based access control

- `Accounts`: may approve/confirm payment actions where the existing workflow permits them.
- `Operations`: cannot confirm down payment.
- Missing or invalid token: `401`.
- Valid token with insufficient role: `403`, `responseCode: "103"`, `responseData: ""`.

Payment confirmation:

`POST /api/v1/postbookings/{postBookingId}/confirm-down-payment`

- Accounts token and valid awaiting-down-payment case: `200`
- Operations token: `403`
- State-changing SQL executes only after authorization succeeds.

## Pre-Booking creation and Dashboard behavior

`POST /api/v1/prebookings` validates the client, movement direction, travel mode, and pet/vaccine payload, then inserts the client, pre-booking, pets, breed-derived vaccine checklist, requested vaccine statuses, and any Export handover records in one MariaDB/MySQL transaction. If a database write fails, the whole request rolls back. The `usp_CreatePreBooking` procedure participates in the caller's transaction and must not issue its own `START TRANSACTION`, `COMMIT`, or `ROLLBACK`.

Export requests create a linked `PostBookings` row in `PendingReview` and a queued `Intake review` task. They are included in Dashboard's intake-review counter and Needs Attention queue. Schedule and month-planning sections include the linked export only after its operational schedule/planning records exist.

Import requests intentionally remain in the Pre-Booking pipeline with stage `NotHandedOver`; they do not create a Post-Booking. Dashboard sections and counters are operational Post-Booking views, so imports are not included there. Use `GET /api/v1/prebookings?stage=NotHandedOver` to view imports.

The current MySQL procedure definition is in `database/mysql/04_mysql_procedures.sql`. Apply `database/mysql/07_mysql_atomic_prebooking.sql` to an existing MySQL/MariaDB database before deploying the updated API; fresh installs get the procedure from script 04. The SQL Server scripts under `backend/migrations/` and `database/` are legacy and are not part of this active MySQL setup path.

### MariaDB/MySQL integration test

The write/read integration tests are opt-in. Point the backend at a disposable database whose name ends in `_test`, set `RUN_MYSQL_INTEGRATION_TESTS=1`, and run `npm test` from `backend`. The suite refuses to run against any other database, uses uniquely named fixtures, verifies persisted rows and Dashboard/list responses, tests rollback after a foreign-key failure, and removes its client, booking, pet, vaccine, and breed fixtures afterward. The regular backend test command skips this suite unless explicitly enabled.

## Endpoint index

| Method | Path | Auth |
|---|---|---|
| GET | `/api/health` | Public |
| POST | `/api/v1/auth/login` | Public |
| GET | `/api/v1/auth/me` | Bearer |
| POST | `/api/v1/auth/refresh` | Refresh cookie |
| POST | `/api/v1/auth/logout` | Current Bearer token or refresh cookie optional |
| GET | `/api/v1/dashboard` | Bearer |
| GET | `/api/v1/prebookings/catalogs` | Bearer |
| GET | `/api/v1/prebookings` | Bearer |
| PATCH | `/api/v1/prebookings/{preBookingId}/pets/{petId}/vaccinations` | Bearer |
| POST | `/api/v1/prebookings` | Bearer |
| GET | `/api/v1/postbookings/catalogs` | Bearer |
| GET | `/api/v1/postbookings` | Bearer |
| POST | `/api/v1/postbookings/{postBookingId}/approve` | Bearer |
| POST | `/api/v1/postbookings/{postBookingId}/confirm-down-payment` | Bearer, Accounts |
| PUT | `/api/v1/postbookings/{postBookingId}/modules/{module}` | Bearer |

## Postman setup

### Collection structure

The verified import contains **6 top-level folders** and **37 requests**:

1. `00 - Authentication and RBAC` - 15 auth/RBAC and refresh/logout requests
2. `00 - Setup and authentication` - health and setup/login verification requests
3. `01 - Pre-Booking` - 5 Phase 1 Pre-Booking requests
4. `02 - Intake and payment workflow` - 3 Post-Booking workflow requests
5. `03 - Post-Booking modules` - 6 Post-Booking module requests
6. `04 - Verify and sign out` - 4 verification/logout requests

The endpoint index above covers Authentication, Pre-Booking, and Post-Booking Phase 1 routes. Duplicate/login and logout entries remain because the collection preserves the existing QA setup flow as well as the dedicated auth/RBAC folder.

1. Import [SandyPaws-CRM.postman_collection.json](./SandyPaws-CRM.postman_collection.json).
2. Import [SandyPaws_Local.postman_environment.json](./SandyPaws_Local.postman_environment.json) or [SandyPaws_Production.postman_environment.json](./SandyPaws_Production.postman_environment.json).
3. Select the environment.
4. Local: use `http://127.0.0.1:4000` only with the backend in development mode, or configure and use local HTTPS. Production mode rejects plain HTTP with HTTP 426.
5. Production: use `https://galactic-darkseagreen-hamster-94.hostingersite.com`; do not add secrets to the collection.
6. Set Accounts, Operations, disabled-account credentials, and `booking_id` to a positive `PostBookingId` in `AwaitingDownPayment`. The Accounts payment request changes that case's state; use a fresh case to repeat it. The Operations request is rejected before changing the case.
7. Enable Postman's automatic cookie jar or cookie handling.
8. Run Authentication and RBAC folder requests in order. Login, health, and refresh explicitly disable collection-level Bearer auth; refresh uses the cookie jar. Protected routes use Bearer tokens.
   - Accounts login
   - Operations login
   - invalid/unknown/disabled login
   - `/me`
   - missing/invalid token
   - refresh, then `Protected Route - Stale Token After Refresh`
   - Accounts and Operations payment confirmation
   - logout
   - refresh after logout, then replay the saved access token against `/me`

The collection asserts `status`, `responseCode`, `responseData`, `expires_in`, `token_type`, and `Cache-Control: no-store` for authentication requests. It verifies the 900-second expiry value but does not wait 15 minutes to generate an expired JWT; the backend lifecycle tests cover actual expired-token rejection (see [TEST_REPORT.md](./TEST_REPORT.md)).
