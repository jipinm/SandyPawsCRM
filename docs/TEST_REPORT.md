# SandyPaws CRM Testing Report

**Test date:** 2026-12-07  
**Environment:** Local Windows development environment; backend on port 4000, Vite on port 5173, SQL Server `SandyPawsCRM`.

> **Current-status note (2026-12-08):** The original report below is a historical SQL Server test snapshot. Its statements that refresh was unimplemented and disabled-account enforcement unavailable are superseded by the current-code audit at the end of this file.

## Executive summary

**Verdict: Not ready for full workflow sign-off.** Builds and automated tests pass, live read-only API calls successfully returned SQL-backed data, and authentication/error-envelope negative cases behaved as expected. Full login and business mutation workflows were not run because the only database employee is a bcrypt-backed Supervisor, while a successful login upgrades that stored hash, and the database contains no booking records or Accounts-role employee. Avoiding those writes preserves the existing database.

The refresh endpoint is not implemented: `POST /api/v1/auth/refresh` returns 404. This was previously deferred under the no-DDL decision because there is no shared session store. Disabled-account enforcement is also unavailable because `dbo.Users` has no active/disabled field.

## Scope and data-safety approach

- Used SQL Server queries in read-only mode for row counts, role/hash metadata, and schema-object counts.
- Exercised GET endpoints, malformed/invalid requests, and an Operations-role payment request that was rejected before SQL access.
- Did not create, update, or delete business records. No schema or DDL scripts were changed.
- Used a locally signed, short-lived test JWT for protected read-only API checks; this does not count as a successful credential login.
- Did not run the full Postman collection because its workflow creates QA records and the API has no cleanup endpoint.

## Scenario results

| Area | Scenario | Result |
|---|---|---|
| Authentication | Unknown email and existing email with an incorrect password | **Pass.** Both returned HTTP 401, code `102`, the same message, `responseData: null`, and no `Set-Cookie`. |
| Authentication | Missing, expired, wrong-issuer, and valid Bearer JWTs | **Pass for tested cases.** Missing/expired/wrong-issuer tokens returned standardized 401; a correctly signed test token was accepted by `/auth/me`. |
| Authentication | Access-token claims and lifetime | **Pass in unit tests.** HS256, `sub`, issuer, audience, and `exp - iat = 900` verified. |
| Authentication | Login rate limit | **Pass in automated test.** Six malformed login attempts produced validation responses followed by HTTP 429/code `107`; login responses were `no-store`. The limiter is per backend process. |
| Authentication | Successful login against the existing SQL employee | **Not run.** The sole employee has a bcrypt hash, and the compatibility path upgrades it on successful login, which would modify an existing DB value. |
| Authentication | Disabled account and refresh/rotation/logout revocation | **Not testable/not implemented.** No active flag or refresh-session store exists. The refresh route returned HTTP 404. |
| Authorization | Operations employee confirming payment | **Pass.** Returned HTTP 403/code `103`; role middleware rejected the request before the SQL procedure. No balance/payment data changed. |
| Authorization | Accounts employee confirming payment | **Not run.** The database contains no Accounts-role employee and no Post-Booking case. |
| Dashboard | Live authenticated read | **Pass.** Dashboard procedure/API returned HTTP 200 with zero attention, schedule, and planning rows, matching the empty business tables. |
| Pre-Booking | Live catalogs and list | **Pass.** Catalogs returned 10 breeds, 6 vaccines, and 10 breed-vaccine relationships; booking and pet lists were empty, matching SQL. |
| Pre-Booking | Invalid request payload | **Pass.** Invalid payload returned HTTP 422/code `106` before database access. |
| Pre-Booking | Create, vaccine update, and persistence/reload | **Not run.** These operations write records; no QA data was created to avoid changing the database. |
| Post-Booking | Live catalogs and operational list | **Pass.** One staff row; no agents or holidays; all case/journey/task collections were empty, matching SQL. |
| Post-Booking | Intake, payment success, journey/MOCCAE/check-in/receiver/task mutations | **Not run.** No case exists; mutation requests would change the database. |
| API errors | Malformed JSON, oversized body, invalid Pre-Booking payload | **Pass after fix.** Returned 400/code `101`, 413/code `109`, and 422/code `106`, respectively, with the standard failure envelope. |
| Frontend | Vite page and API proxy | **Pass.** Frontend returned 200; `/api/health` through the proxy returned 200 with the expected envelope. |
| Frontend | Login page and failed-login rendering | **Pass.** Login form rendered; unknown email and incorrect password showed the same generic message. Reload returned to sign-in because refresh restoration is unavailable. |
| Frontend | Authenticated Dashboard/Pre-/Post-Booking screen rendering | **Not run.** No successful real login was performed, so authenticated screens could not be exercised in-browser. |
| Mock-data check | Store and catalog source | **Pass by inspection/live reads.** `useBookingStore` loads the dashboard, bookings, operational data, and catalogs through API calls. The live catalog counts matched SQL; business records were genuinely empty. |

### Live SQL data snapshot

Before and after the tests, the database contained:

- `Users`: 1 (role `Supervisor`, password hash type `bcrypt`)
- `Breeds`: 10; `BreedVaccines`: 10; `Vaccines`: 6
- `Clients`, `PreBookings`, `Pets`, `PostBookings`, `PostBookingTasks`, `ExportJourneys`, `FlightLegs`, `MoccaeVisits`, `FlightDayCheckIns`, and `AirportTransfers`: 0
- QA-tagged clients and bookings: 0
- Schema objects: 23 tables, 11 views, 6 procedures

No DML/DDL was performed. Counts and schema-object totals were unchanged after testing.

## Bugs found and fixes

1. **Malformed JSON incorrectly surfaced as HTTP 500.** The Express JSON parser error fell through the generic handler. It now returns HTTP 400/code `101` with the standard envelope; verified live and with an automated regression test.
2. **Oversized request bodies lacked a proper API failure mapping.** Bodies over 1 MiB now return HTTP 413/code `109`; covered by an automated boundary test.
3. **Empty breed catalog text implied sample data.** Changed “No sample breeds” to “No breeds available”; breed choices are sourced from the API catalog.
4. **Pre-Booking breed IDs were omitted for mixed-case pet types.** The form's pet type could be `Dog` while the catalog comparison expected lowercase, causing a selected breed to be sent with `breedId: null`. Breed matching now normalizes both values; focused regression tests cover mixed-case matches and unavailable breeds. A live create/save/reload was not run because it would modify the existing database.

## Build, test, API documentation, and Postman

- Backend: `npm run build` **passed**; `npm test` **passed (15 tests)**.
- Frontend: `npm run build` **passed**; `npm test` **passed (10 tests)**, including the new breed-ID regression cases.
- Postman collection/environment JSON parsed successfully; all **27** embedded scripts parsed. All **8** saved response bodies parse as JSON; examples cover login, current-user auth, malformed JSON, missing Bearer auth, payment authorization, and Pre-Booking creation.
- The full Postman collection was **not executed** because it creates persistent QA business records. Importability was validated by JSON/schema-shape inspection and script parsing, not by opening Postman.
- Updated [API_REFERENCE.md](./API_REFERENCE.md) and [SandyPaws-CRM.postman_collection.json](./SandyPaws-CRM.postman_collection.json); the local environment is [SandyPaws-Local.postman_environment.json](./SandyPaws-Local.postman_environment.json).

## Remaining issues and sign-off requirements

1. **High — Refresh sessions:** No refresh route, persistent session rotation/revocation, Strict/HttpOnly/Secure refresh cookie, or 13-minute frontend refresh exists. A shared store must be approved and configured before this requirement can pass. Until then, logout clears frontend memory only; a copied JWT remains usable until expiry.
2. **High — Disabled employees:** `dbo.Users` has no active/disabled status column or existing status source; login cannot distinguish disabled employees without an approved data contract.
3. **High — Positive role/workflow path:** The database has no Accounts employee or booking/case data. Obtain an authorized Accounts test account and isolated test records before verifying successful payment confirmation and downstream workflow persistence.
4. **Medium — Multi-instance login throttling:** Current rate limiting is process-local; use shared rate-limit storage or an edge/gateway policy for horizontally scaled deployments.
5. **Low / product clarification — Dashboard Operations scope:** The UI presents an Operations scope selector with only “All Operations” and no filtering behavior. It was left unchanged because no filter contract or available scope values were specified.
6. Previously documented mutation caveats (receiver payload requirements, taxi-transfer SQL behavior, `sameAddress` persistence, and schedule timezone representation) were not re-tested because the relevant records and workflows are absent. They remain unverified, not confirmed fixes.

## Current Authentication and Token Lifecycle Audit (2026-12-08)

### Executive verdict

**Ready for Talat's QA handover on a single backend process.** Access-token state is compared on every protected request; refresh and logout no longer depend on a database token table. The in-memory registry is intentionally cleared on process restart, so users must sign in again after a restart. The updated MySQL migration drops any existing `RefreshSessions` table when applied.

### Requirement status

| Area | Status | Finding |
|---|---|---|
| Protected-route coverage | **Pass** | All business routes are behind `requireAuth`, which validates Bearer JWTs, latest-token state, and active-user status. |
| Bearer parsing and JWT validation | **Pass** | Protected routes require a single `Bearer <token>` header. Verification checks HS256 signature, issuer, audience, required claims, and expiry. |
| Access-token lifetime and login response | **Pass** | Access tokens expire after 900 seconds; login returns `access_token`, `token_type: "Bearer"`, `expires_in: 900`, and the employee. |
| Refresh/re-issue cadence | **Pass** | The frontend schedules refresh at `exp - 2 minutes` (about minute 13), shares concurrent renewal attempts, and retries once after a 401. |
| Latest access-token comparison | **Pass** | Each protected request must match the current in-memory access-token digest. Login and refresh replace it; logout and observed account deactivation invalidate it. |
| No database token table | **Pass** | Runtime has no token/session-table dependency. The updated migration drops the former `RefreshSessions` table. |
| Email/password login contract | **Pass** | Login continues to accept `{ email, password }`; no `username` field change was made. |
| Lifecycle test coverage | **Pass** | Tests exercise valid, invalid-issuer, expired, tampered, missing/malformed, stale, refresh replay, logout, deactivation, and email-login cases. |

### Route-by-route audit

Route mounts are in [app.ts](../backend/src/app.ts); router guards and handlers are in [auth.routes.ts](../backend/src/modules/auth/auth.routes.ts), [dashboard.routes.ts](../backend/src/modules/dashboard/dashboard.routes.ts), [prebooking.routes.ts](../backend/src/modules/prebookings/prebooking.routes.ts), and [postbooking.routes.ts](../backend/src/modules/postbookings/postbooking.routes.ts).

| Method | Endpoint | Public / Protected | Auth guard and Bearer validation | Notes |
|---|---|---|---|---|
| GET | `/api/health` | Public | None | Production HTTPS enforcement still applies. |
| POST | `/api/v1/auth/login` | Public | No Bearer; login rate-limited | Accepts `email` and `password`. |
| GET | `/api/v1/auth/me` | Protected | `requireAuth`; Bearer JWT verified | Any valid token role. |
| POST | `/api/v1/auth/refresh` | Protected by refresh cookie | Cookie/session checks; no Bearer by design | Missing/invalid session returns 401. |
| POST | `/api/v1/auth/logout` | Public; current Bearer and/or refresh cookie optional | Invalidates the matching current in-memory token state | Clears the cookie; invalidated access and refresh tokens are rejected. |
| GET | `/api/v1/dashboard` | Protected | Router-level `requireAuth` | Any authenticated role. |
| GET | `/api/v1/prebookings/catalogs` | Protected | Router-level `requireAuth` | Any authenticated role. |
| GET | `/api/v1/prebookings` | Protected | Router-level `requireAuth` | Any authenticated role. |
| PATCH | `/api/v1/prebookings/:preBookingId/pets/:petId/vaccinations` | Protected | Router-level `requireAuth` | Any authenticated role. |
| POST | `/api/v1/prebookings` | Protected | Router-level `requireAuth` | Any authenticated role. |
| GET | `/api/v1/postbookings/catalogs` | Protected | Router-level `requireAuth` | Any authenticated role. |
| GET | `/api/v1/postbookings` | Protected | Router-level `requireAuth` | Any authenticated role. |
| POST | `/api/v1/postbookings/:postBookingId/approve` | Protected | Router-level `requireAuth` | No role-specific restriction; any authenticated user can approve. |
| POST | `/api/v1/postbookings/:postBookingId/confirm-down-payment` | Protected | Router-level `requireAuth` plus `requireRole('Accounts')` | Non-Accounts role receives 403. |
| PUT | `/api/v1/postbookings/:postBookingId/modules/:module` | Protected | Router-level `requireAuth` | Any authenticated role. |

No protected business endpoint bypasses Bearer validation. Refresh and logout are deliberate cookie-based exceptions, not Bearer routes.

### JWT and authorization behavior

- [auth.ts](../backend/src/shared/middleware/auth.ts) reads the `Authorization` header and accepts only `Bearer <non-whitespace-token>`. Missing or malformed scheme returns HTTP 401 / response code `102`; invalid, tampered, expired, or stale JWTs also return HTTP 401 / code `102`.
- [accessToken.ts](../backend/src/shared/auth/accessToken.ts) signs HS256 access JWTs with a unique `jti`, `sub`, issuer, audience, and a 900-second expiry. Verification pins HS256 and validates signature, issuer, audience, and required claims.
- Role checks are case-insensitive. Only down-payment confirmation has an explicit `Accounts` role guard; the approval route is authenticated but not role-restricted.
- `requireAuth` checks latest-token state and queries `Users.IsActive` on each protected request. An inactive or missing user invalidates the process-local session. The check is repeated after the query to reject a token superseded while the query was in flight.
- Login accepts `email` and `password`; the agreed email login contract remains unchanged.

### Refresh storage and latest-token findings

- No access token or refresh token is stored in a database table. [tokenSessionStore.ts](../backend/src/shared/auth/tokenSessionStore.ts) keeps only SHA-256 digests in process memory, keyed by user ID.
- Login replaces the user's latest access/refresh digests. Refresh validates the current refresh digest and its 30-day in-memory expiry, checks `Users.IsActive`, and atomically replaces both digests. Logout invalidates the matching current state.
- The refresh cookie is `HttpOnly`, `SameSite=Strict`, scoped to `/api/v1/auth`, and `Secure` in production.
- The frontend [httpClient.js](../frontend/src/shared/httpClient.js) schedules renewal 120 seconds before JWT expiry (780 seconds after issue for a 900-second JWT), sends the refresh cookie with `credentials: 'include'`, shares concurrent renewals, and retries a protected request once after successful renewal.
- Each newly issued access token has a unique `jti`, so same-second refreshes still yield a distinct token. The latest-token digest check rejects superseded tokens immediately after refresh or another login.
- `database/mysql/06_mysql_users_active.sql` preserves the idempotent `Users.IsActive` migration and drops the former `RefreshSessions` table if present. Apply it on the target database; this code change does not claim that a live database has already been migrated.
- The process-local registry is cleared on restart and is not shared across multiple Node.js workers. The deployment must use one process or sticky routing; after restart, users must log in again.

### Edge cases and verification coverage

- **Invalid, tampered, expired, missing, or malformed Bearer token:** Rejected with the standardized 401 envelope.
- **Stale access or refresh token:** Rejected after login supersession, refresh rotation, or logout.
- **Inactive account:** Login and refresh reject it; the first protected request after deactivation invalidates the current in-memory session.
- Backend tests/build and frontend tests/build pass. The auth lifecycle API tests use a mocked Users query and confirm no SQL statement references a refresh-token table.
- The original 2026-12-07 report above is retained as a historical SQL Server test snapshot; its refresh/disabled-account statements do not describe the current MySQL backend. [AUTH_MIGRATION_AUDIT.md](../database/AUTH_MIGRATION_AUDIT.md) contains the current auth summary.

### Handover notes

1. Apply `database/mysql/06_mysql_users_active.sql` to remove `RefreshSessions` from an existing database while preserving `Users.IsActive`.
2. Keep the backend on one process or configure sticky routing; the required latest-token state is in memory and is not shared or durable.
3. Expect users to sign in again after a backend restart.

## Live Local API Verification (2026-12-08)

### Environment and data safety

- Final test target: local MariaDB/MySQL at `127.0.0.1:3306`, database `sandypawscrm`. DB connectivity and the backend's 32-byte base64 JWT-secret validation both passed after local configuration was corrected.
- The database has `Users.IsActive`; neither `RefreshSessions` nor `refresh_sessions` exists.
- QA credentials were compared to the stored Argon2 hashes without printing passwords or hashes. Accounts and Operations are active and matched their configured passwords. The inactive QA fixture `disabled@sandypaws.qa` has role `Supervisor`, `IsActive=0`, and a matching test password; login correctly rejects it.
- The configured port 4000 was already occupied and was not stopped or replaced. Its public health endpoint returned HTTP 200 / code `000`. A separate backend process was started on port 4001 for the DB-backed tests, sent `X-Forwarded-Proto: https` to satisfy production-mode HTTPS enforcement, and stopped after testing.
- Baseline and final counts were zero for Clients, PreBookings, Pets, PostBookings, ExportJourneys, FlightLegs, MoccaeVisits, FlightDayCheckIns, AirportTransfers, and PostBookingTasks.
- A uniquely named Export Pre-Booking and linked Post-Booking were created to test successful write flows. Approval/payment state, one pet vaccination, a journey, MOCCAE visit, check-in, receiver, and task were exercised; all records were deleted afterward and the listed business counts returned to zero. The Accounts `IsActive` flag was also temporarily disabled to verify invalidation, then restored; the old token remained invalid and a fresh login succeeded.

### Per-API Test Report

| Method & endpoint | Auth requirement | Scenarios executed | Actual HTTP status and response notes | Status |
|---|---|---|---|---|
| `GET /api/health` | Public | Health request; success envelope | `200`, code `000`, `responseData.status="ok"` | **Pass** |
| `POST /api/v1/auth/login` | Public | Accounts and Operations valid credentials; wrong password; unknown email; inactive seeded account; invalid email | Valid logins `200`, code `000`, `expires_in=900`, Bearer token and user returned; wrong/unknown/inactive `401`, code `102`; malformed email `422`, code `106`. Refresh cookie had HttpOnly/Secure/SameSite=Strict flags. | **Pass** |
| `GET /api/v1/auth/me` | Bearer protected | Valid token; missing, malformed, wrong-scheme, invalid, tampered, expired, wrong-issuer; stale after refresh; after logout | Valid/current `200`, code `000`; all missing/invalid/expired/tampered/stale cases `401`, code `102`. After account deactivation, old token remained rejected even after reactivation. | **Pass** |
| `POST /api/v1/auth/refresh` | Refresh cookie | Missing cookie; valid rotation; superseded cookie; after logout | Missing, superseded, or logged-out cookie `401`, code `102`; current cookie `200`, code `000`, new Bearer token with `expires_in=900`. | **Pass** |
| `POST /api/v1/auth/logout` | Optional current Bearer and/or refresh cookie | Logout with both tokens; Operations logout; verify post-logout access and refresh rejection | Logout `200`, code `000`, cookie cleared; supplied current access and refresh tokens then returned `401`. | **Pass** |
| `GET /api/v1/dashboard` | Bearer protected | Valid Accounts token with valid `asOf`; missing and invalid Bearer | Authorized request `200`, code `000`; missing/invalid token `401`, code `102`. | **Pass** |
| `GET /api/v1/prebookings/catalogs` | Bearer protected | Authorized catalog read; missing and invalid Bearer | Authorized request `200`, code `000`, breed/vaccine arrays returned; missing/invalid token `401`, code `102`. | **Pass** |
| `GET /api/v1/prebookings` | Bearer protected | `stage=NotHandedOver`; unfiltered list; verify created item and stage filter; missing and invalid Bearer | Authorized queries `200`, code `000`; unfiltered list included the disposable Export booking; `NotHandedOver` correctly excluded it because it had a linked Post-Booking. Missing/invalid token `401`, code `102`. | **Pass** |
| `PATCH /api/v1/prebookings/:preBookingId/pets/:petId/vaccinations` | Bearer protected | Missing/invalid Bearer; malformed IDs/body; valid update; unknown vaccine | Missing/invalid `401`, code `102`; malformed input `422`, code `106`; valid update `200`, code `000`; unknown vaccine record `404`, code `104`. | **Pass** |
| `POST /api/v1/prebookings` | Bearer protected | Missing/invalid Bearer; invalid body; valid disposable Export booking | Missing/invalid `401`, code `102`; invalid body `422`, code `106`; valid create `201`, code `000`, linked Pre-/Post-Booking IDs returned. Created records were cleaned up. | **Pass** |
| `GET /api/v1/postbookings/catalogs` | Bearer protected | Authorized catalog read; missing and invalid Bearer | Authorized request `200`, code `000`, staff/agent arrays returned; missing/invalid token `401`, code `102`. | **Pass** |
| `GET /api/v1/postbookings` | Bearer protected | Authorized empty and created-case reads; missing and invalid Bearer | Authorized requests `200`, code `000`; created case and module data were readable; missing/invalid token `401`, code `102`. | **Pass** |
| `POST /api/v1/postbookings/:postBookingId/approve` | Bearer protected | Missing/invalid Bearer; invalid ID; valid approval using Operations | Missing/invalid `401`, code `102`; invalid ID `422`, code `106`; valid approval `200`, code `000`. | **Pass** |
| `POST /api/v1/postbookings/:postBookingId/confirm-down-payment` | Bearer protected; Accounts role | Missing/invalid Bearer; invalid ID; Operations denial; valid Accounts confirmation | Missing/invalid `401`, code `102`; invalid ID `422`, code `106`; Operations `403`, code `103`; Accounts `200`, code `000`. | **Pass** |
| `PUT /api/v1/postbookings/:postBookingId/modules/:module` | Bearer protected | Missing/invalid Bearer; invalid module/body; valid `journey`, `moccae`, `checkin`, `receiver`, and `tasks` payloads | Missing/invalid `401`, code `102`; invalid input `422`, code `106`; all five valid module saves `200`, code `000`. Temporary module data was cleaned up. | **Pass** |

All protected routes were separately sent missing and invalid Bearer headers; each returned the standardized 401 / code `102`. The route inventory above covers every route mounted by `backend/src/app.ts`; no additional API router was registered.

### Findings and disposition

- No application defect was found during the completed live route checks.
- The first test run had one **test-harness assertion error**, not an API failure: it expected an Export booking with a linked Post-Booking to appear under `stage=NotHandedOver`. A follow-up verified that the unfiltered list includes the record and that the filter correctly excludes it.
- An initial local configuration attempt still pointed at the Hostinger DB and had invalid credentials; no DB-backed request was made against that target. After the local `.env` was corrected, loopback DB access and JWT-secret validation passed.
- Runtime SQL uses no refresh-token table. A repository search found only the migration's intentional table drop and documentation/test references.
- No API or schema fix is currently required. The existing operational limitation remains: token state is process-local, so sign-in is required again after a backend restart.

## Auth-Only Local Postman Scope Verification (2026-12-08)

### Setup and scope

- Used the requests and local test-account variables in [SandyPaws-CRM.postman_collection.json](./SandyPaws-CRM.postman_collection.json) and [SandyPaws_Local.postman_environment.json](./SandyPaws_Local.postman_environment.json). Credential values are intentionally not recorded here.
- Port 4000 already had a listener, so the backend was started on port 4001 with a process-only `NODE_ENV=development` override. The existing listener was left untouched, no `.env` or application files were changed, and the temporary backend was stopped after verification.
- HTTP requests were sent to the local backend using the collection's methods, paths, auth headers, and body values. The test harness maintained the refresh cookie and mirrored the collection's token rotation/logout variable flow.
- Only health and authentication/logout requests were sent. No Pre-Booking, Post-Booking, payment, dashboard, or other business-data requests were sent; no business records were created or changed.

### Executed request results

| Request | Expected HTTP | Actual HTTP | Notes | Result |
|---|---:|---:|---|---|
| `GET /api/health` | 200 | 200 | Success envelope, code `000`; health status `ok`. | **Pass** |
| `POST /api/v1/auth/login` — valid Accounts | 200 | 200 | Accounts login; Bearer token, `expires_in=900`, refresh cookie set. | **Pass** |
| `POST /api/v1/auth/login` — valid Operations | 200 | 200 | Operations login; Bearer token and `expires_in=900`. | **Pass** |
| `POST /api/v1/auth/login` — selected test user | 200 | 200 | Default Accounts login; Bearer token and `expires_in=900`. | **Pass** |
| `POST /api/v1/auth/login` — invalid password | 401 | 401 | Generic credential rejection, code `102`. | **Pass** |
| `POST /api/v1/auth/login` — unknown email | 401 | 401 | Generic credential rejection, code `102`. | **Pass** |
| `POST /api/v1/auth/login` — disabled account | 401 | 401 | Inactive account rejected, code `102`. | **Pass** |
| `GET /api/v1/auth/me` — current employee | 200 | 200 | Returned authenticated Accounts user. | **Pass** |
| `GET /api/v1/auth/me` — missing token | 401 | 401 | Missing Bearer rejected, code `102`. | **Pass** |
| `GET /api/v1/auth/me` — invalid token | 401 | 401 | Invalid Bearer rejected, code `102`. | **Pass** |
| `POST /api/v1/auth/refresh` | 200 | 200 | Rotated access token and refresh cookie; Bearer type, `expires_in=900`, no-store response. | **Pass** |
| `GET /api/v1/auth/me` — stale token after refresh | 401 | 401 | Superseded access token rejected, code `102`. | **Pass** |
| `POST /api/v1/auth/logout` — Authentication/RBAC | 200 | 200 | Logout succeeded and refresh cookie cleared. | **Pass** |
| `POST /api/v1/auth/refresh` — after logout | 401 | 401 | Logged-out refresh cookie rejected, code `102`. | **Pass** |
| `POST /api/v1/auth/login` — malformed JSON | 400 | 400 | Standard malformed-body response, code `101`. | **Pass** |
| `POST /api/v1/auth/login` — Setup login | 200 | 200 | Accounts login; Bearer token and `expires_in=900`. | **Pass** |
| `GET /api/v1/auth/me` — Setup current user | 200 | 200 | Returned authenticated Accounts user. | **Pass** |
| `POST /api/v1/auth/logout` — final sign-out | 200 | 200 | Logout succeeded and refresh cookie cleared. | **Pass** |
| `GET /api/v1/auth/me` — saved token after logout | 401 | 401 | Replayed pre-logout token rejected, code `102`. | **Pass** |

**Summary:** 19 requests executed, 19 passed, 0 failed.

### Requests skipped

The following requests were excluded as requested:

- Authentication/RBAC payment checks: Accounts and Operations `POST /api/v1/postbookings/{{booking_id}}/confirm-down-payment`.
- `01 - Pre-Booking`: `GET /api/v1/prebookings/catalogs`, `POST /api/v1/prebookings`, `GET /api/v1/prebookings`, `PATCH /api/v1/prebookings/{{preBookingId}}/pets/{{petId}}/vaccinations`, and `GET /api/v1/prebookings?stage=PendingReview`.
- `02 - Intake and payment workflow`: `GET /api/v1/postbookings/catalogs`, `POST /api/v1/postbookings/{{postBookingId}}/approve`, and `POST /api/v1/postbookings/{{postBookingId}}/confirm-down-payment`.
- `03 - Post-Booking modules`: `PUT /api/v1/postbookings/{{postBookingId}}/modules/journey`, `GET /api/v1/postbookings` (journey capture), and `PUT` requests for the `moccae`, `checkin`, `receiver`, and `tasks` modules.
- `04 - Verify and sign out`: `GET /api/v1/postbookings` (saved data verification) and `GET /api/v1/dashboard` were not part of this auth-only run.

No application defect was found in the tested scope. The local health, email/password login, Bearer validation, refresh rotation, stale-token rejection, and logout flows passed.

