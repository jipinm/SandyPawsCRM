# SandyPaws SQL Server to MySQL/MariaDB Migration Report

## Target and assumptions

- Target: **MariaDB-compatible SQL** using InnoDB and built-in JSON functions; validate against the installed MariaDB release.
- Storage: **InnoDB**.
- Character set/collation: **utf8mb4 / utf8mb4_unicode_ci**.
- Database name: **SandyPawsCRM**.
- Schema names are removed as MySQL object names: `dbo.Users` becomes `` `Users` ``.

## Audit result

Files found in the database and migration scope:

- `database/01_create_database_and_tables.sql`
- `database/02_views.sql`
- `database/03_procedures_and_triggers.sql`
- `backend/scripts/seed-dev-data.sql`
- `backend/migrations/004_phase1_pet_name.sql`

## Converted deliverables

- `database/mysql/01_mysql_ddl.sql`: 23 tables, keys, foreign keys, named constraints, and `PetName`
- `database/mysql/02_mysql_seed.sql`: breed, vaccine, and breed-vaccine seed data
- `database/mysql/02b_mysql_petname_migration.sql`: idempotent `PetName` column migration
- `database/mysql/03_mysql_views.sql`: 11 converted views plus the case-reference function
- `database/mysql/04_mysql_procedures.sql`: six stored procedures
- `database/mysql/05_mysql_triggers.sql`: converted trigger business rules

No application, ORM, API, frontend, configuration, or non-SQL files were changed.

## Object count

- Tables: 23
- Views: `vw_JourneyContext`, `vw_JourneySchedule`, `vw_LatestFlightLegStatus`, `vw_CaseOverview`, `vw_PreBookingPipeline`, `vw_PostBookingPipeline`, `vw_DashboardMetrics`, `vw_NeedsAttention`, `vw_TodayAndUpcoming`, `vw_MonthPlannedDateTbd`, `vw_JourneyRouteChecks`
- Function: `fn_CaseReference`
- Procedures: `usp_CreatePreBooking`, `usp_ApproveIntake`, `usp_ConfirmDownPayment`, `usp_AssignTask`, `usp_AddFlightLegStatus`, `usp_GetDashboard`
- Triggers: converted insert/update trigger rules for the core constraints

## Faithful mappings

- `IDENTITY(1,1)` to `AUTO_INCREMENT`
- `NVARCHAR(n)` to `VARCHAR(n)` with utf8mb4
- `BIT` to `TINYINT(1)`
- `DATETIME2(3)` to `DATETIME(3)`
- `DATETIMEOFFSET(0)` to `DATETIME(0)`
- `TINYINT` to `TINYINT UNSIGNED` where used for month values
- `GETUTCDATE()`/`SYSUTCDATETIME()` to `UTC_TIMESTAMP(...)`
- `ISNULL` to `COALESCE`
- `OPENJSON` to a MariaDB-compatible `JSON_EXTRACT`/`JSON_LENGTH` loop
- T-SQL `TOP` and `OUTER/CROSS APPLY` to MySQL correlated subqueries or `LIMIT`
- T-SQL `inserted`/`deleted` to trigger `NEW`/`OLD`
- `THROW` to `SIGNAL SQLSTATE '45000'`

## Data and parity risks

1. **Timezone offsets:** SQL Server `DATETIMEOFFSET` preserves an original UTC offset; MySQL `DATETIME` does not. For standalone fidelity, the converted columns store the supplied wall-clock/offset value as `DATETIME(0)`, but the original offset is not preserved. Application/session timezone handling must be defined separately before production cutover.
2. **MariaDB compatibility:** `usp_CreatePreBooking` uses `JSON_VALID`, `JSON_TYPE`, `JSON_LENGTH`, and `JSON_EXTRACT` instead of `JSON_TABLE` for compatibility with MariaDB installations that do not support `JSON_TABLE`. Verify these JSON functions and stored-program syntax against the exact installed release.
3. **Unique NULL semantics:** SQL Server and MySQL differ for some unique constraints containing nullable columns. `UQ_DestinationHolidays_Entry` and similar nullable constraints need row-level verification.
4. **Airport and country uppercase checks:** MySQL uses `REGEXP '^[A-Z]{n}$'`; input collation and binary behavior should be tested with the exact application inputs.
5. **Trigger parity:** T-SQL combined insert/update triggers are split into MySQL insert/update triggers because MySQL supports only one trigger type/event per trigger name. Review all triggers in `05_mysql_triggers.sql` against application writes.
6. **Windows timezone names:** `DestinationTimeZone` remains a source string column. SQL Server `AT TIME ZONE` behavior has no exact MySQL/Dashboard equivalent; IANA or application-zone mapping must be configured and tested.
7. **One-to-one system functions:** T-SQL `SYSDATETIMEOFFSET`, `DATENAME(TZOFFSET)`, and `DATEFROMPARTS` are not directly equivalent. UTC timestamps and MySQL `DATE_FORMAT` are used instead.

## Required standalone setup

Run in order:

1. Start the target MariaDB server and record its version with `SELECT VERSION();`.
2. Create or reset a disposable database only; do not point application code at it:
   `mysql -u root -p`
3. Run `database/mysql/01_mysql_ddl.sql`.
4. Run `database/mysql/02_mysql_seed.sql`.
5. Run `database/mysql/02b_mysql_petname_migration.sql`.
6. Run `database/mysql/03_mysql_views.sql`.
7. Run `database/mysql/04_mysql_procedures.sql`.
8. Run `database/mysql/05_mysql_triggers.sql`.

## Standalone verification checklist

- Compare table count: exactly 23 tables.
- Confirm all primary keys, unique keys, foreign keys, and check constraints with `SHOW CREATE TABLE`.
- Verify seed counts for Breeds, Vaccines, and BreedVaccines.
- Verify `PetName` exists in `Pets` once and is nullable.
- Test UTF-8 creation and updates with Arabic/Unicode text.
- Test every `AUTO_INCREMENT` table with one insert and a rollback.
- Test foreign-key reject behavior and cascade expectations.
- Test `usp_CreatePreBooking` with valid and invalid JSON arrays.
- Test the Export and Import paths, then verify one Post-Booking task for Export.
- Test `usp_ApproveIntake` and `usp_ConfirmDownPayment` with valid, repeated, and invalid state transitions.
- Test `usp_AssignTask` for queued, assigned, and completed cases.
- Test `usp_GetDashboard` and each view with the seed/test fixtures.
- Test all trigger reject/error numbers 50001-50018.
- Verify UTC behavior and document timezone assumptions before application integration.
- Dump the standalone database and restore it into a clean MySQL instance.
- Compare source and target row counts/table-by-table before application changes.
