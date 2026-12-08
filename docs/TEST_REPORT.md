# SandyPaws CRM Testing Report

**Test date:** 2026-12-07  
**Environment:** Local Windows development environment; backend on port 4000, Vite on port 5173, SQL Server `SandyPawsCRM`.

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

