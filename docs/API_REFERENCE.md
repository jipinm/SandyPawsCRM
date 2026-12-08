# SandyPaws CRM API Reference

## Base URL and HTTPS

- Local HTTP: `http://127.0.0.1:4000`
- Local HTTPS alternative: set `HTTPS_KEY_PATH` and `HTTPS_CERT_PATH`, then start the Node.js server.
- Production: use `https://<production-domain>`.
- Set `base_url` in the Postman Local or Production environment.
- In `NODE_ENV=production`, plain HTTP is rejected with HTTP 426.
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
- `iat`: issue time
- `exp`: exactly 900 seconds after issue

`JWT_SECRET` must be the same 32-byte base64 key across Node.js instances. It is never returned to clients.

## Refresh session cookie

Login and refresh set a refresh token cookie named `refresh_token`:

- `HttpOnly`
- `Secure` in production
- `SameSite=Strict`
- Path: `/api/v1/auth`

Only a SHA-256 hash of the refresh token is persisted in MariaDB/MySQL `RefreshSessions`. Rotation atomically revokes the old session and creates a replacement session.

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

1. validates session existence, expiry, revocation, and active employee status;
2. atomically revokes/replaces the refresh session;
3. returns a new 900-second access JWT.

Success returns `200`, `Cache-Control: no-store`, and the same access-token fields as login.

Missing, expired, revoked, or disabled-session refresh returns `401`, `responseCode: "102"`, `responseData: ""`.

Concurrent refresh requests share one frontend renewal attempt. A successful rotation invalidates the previous refresh session.

### Logout

`POST /api/v1/auth/logout` — refresh cookie optional

Success `200`, with `responseData: {}`. The server revokes the refresh session and clears the cookie. Refresh after logout returns `401`.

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

## Endpoint index

| Method | Path | Auth |
|---|---|---|
| GET | `/api/health` | Public |
| POST | `/api/v1/auth/login` | Public |
| GET | `/api/v1/auth/me` | Bearer |
| POST | `/api/v1/auth/refresh` | Refresh cookie |
| POST | `/api/v1/auth/logout` | Refresh cookie optional |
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

The verified import contains **6 top-level folders** and **36 requests**:

1. `00 - Authentication and RBAC` - 14 auth/RBAC and refresh/logout requests
2. `00 - Setup and authentication` - health and legacy setup/login requests
3. `01 - Pre-Booking` - 5 Phase 1 Pre-Booking requests
4. `02 - Intake and payment workflow` - 3 Post-Booking workflow requests
5. `03 - Post-Booking modules` - 6 Post-Booking module requests
6. `04 - Verify and sign out` - 4 verification/logout requests

The endpoint index above covers Authentication, Pre-Booking, and Post-Booking Phase 1 routes. Duplicate/login and logout entries remain because the collection preserves the existing QA setup flow as well as the dedicated auth/RBAC folder.

1. Import [SandyPaws-CRM.postman_collection.json](./SandyPaws-CRM.postman_collection.json).
2. Import [SandyPaws_Local.postman_environment.json](./SandyPaws_Local.postman_environment.json) or [SandyPaws_Production.postman_environment.json](./SandyPaws_Production.postman_environment.json).
3. Select the environment.
4. Local: use `http://127.0.0.1:4000` or an enabled local HTTPS origin.
5. Production: replace `base_url` with the HTTPS production origin only; do not add secrets to the collection.
6. Set Accounts, Operations, disabled-account credentials, and `booking_id`.
7. Enable Postman's automatic cookie jar or cookie handling.
8. Run Authentication and RBAC folder requests in order:
   - Accounts login
   - Operations login
   - invalid/unknown/disabled login
   - `/me`
   - missing/invalid token
   - refresh
   - Accounts and Operations payment confirmation
   - logout
   - refresh after logout

The collection asserts `status`, `responseCode`, `responseData`, `expires_in`, `token_type`, and `Cache-Control: no-store` for authentication requests.
