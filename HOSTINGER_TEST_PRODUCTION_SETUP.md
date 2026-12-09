# SandyPaws Hostinger Test-Production Deployment Guide

This package is for a Hostinger Manager QA / test-production deployment of:

- MariaDB/MySQL database: use the exact database name assigned in Hostinger hPanel
- Backend: Express/Node.js in `backend/`
- Frontend: React/Vite static build in `frontend/dist/`
- Postman collection: `docs/SandyPaws-CRM.postman_collection.json`
- Production environment: `docs/SandyPaws_Production.postman_environment.json`

## 1. Hostinger prerequisites

### Server requirements

Use Node.js 22.x for the backend and frontend build.

After preparing `SandyPawsCRM-build-upload`, run `.\package-hostinger.ps1` from the source workspace to create a zip. It excludes local `.env` files, native `node_modules`, and private keys while checking that the backend, frontend, and SQL deployment files are included. Use `-Force` only when intentionally replacing an existing zip.

The repository requires:

- Backend entry point: `backend/server.js` (loads `backend/dist/server.js`)
- Backend build: `npm run build`
- Backend start: `npm start` (or `node server.js` from `backend/`)
- Compiled entry point: `node dist/server.js` from `backend/`
- Frontend build: `cd frontend && npm run build`
- Static output: `frontend/dist/`
- MariaDB: 10.4 or a compatible MariaDB/MySQL server
- HTTPS certificate: enable it for the Hostinger demo/domain URL

Keep the backend and frontend under the same HTTPS origin for the safest cookie and CORS behavior.

Examples:

- Frontend: `https://qa.example-demo-hostinger.com/`
- API reverse proxy: `https://qa.example-demo-hostinger.com/api`
- Node listener: `127.0.0.1:4000`

Do not use the `JWT_EXPIRES_IN` setting from old environment files. The implementation fixes access JWT lifetime at 900 seconds.

### Deploy from the GitHub repository

The deployment repository is `https://github.com/jipinm/SandyPawsCRM.git`, with the deployment branch named `main`.

For a new SSH deployment, clone the repository into the chosen application directory:

```bash
git clone https://github.com/jipinm/SandyPawsCRM.git
cd SandyPawsCRM
```

For subsequent deployments from that checkout:

```bash
cd /path/to/SandyPawsCRM
git pull origin main
```

Alternatively, in Hostinger hPanel Git deployment, configure:

- Repository URL: `https://github.com/jipinm/SandyPawsCRM.git`
- Branch: `main`
- Deployment directory: the application/repository root

After cloning or deploying the repository, create `backend/.env` from the safe template, import the database files in the migration order below, then install/build/seed both projects:

Replace `YOUR_DATABASE_NAME` in the examples with the exact database name assigned in Hostinger hPanel.

```bash
cd /path/to/SandyPawsCRM
cp backend/.env.production.example backend/.env
chmod 600 backend/.env
# Edit backend/.env with the database credentials and unique QA passwords.

mysql -u root -p YOUR_DATABASE_NAME < database/mysql/01_mysql_ddl.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/02_mysql_seed.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/02b_mysql_petname_migration.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/03_mysql_views.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/04_mysql_procedures.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/05_mysql_triggers.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/06_mysql_users_active.sql

cd backend
# Run npm ci on Hostinger Node 22.x; do not upload platform-specific node_modules.
npm ci
npm run build
npm run seed:qa
cd ../frontend
npm ci
npm run build
```

The seed command prints the QA emails and `booking_id`, but does not print passwords. Use the three `QA_*_PASSWORD` values you set in the ignored `backend/.env` when populating the Postman environment. Never commit or send `backend/.env`.

### SSL and reverse proxy

Enable SSL for the Hostinger domain/subdomain.

Configure the reverse proxy or Hostinger Node.js application to:

- forward `/api/*` to `http://127.0.0.1:4000`
- preserve `Host`
- preserve `X-Forwarded-For`
- send `X-Forwarded-Proto: https`
- strip or normalize conflicting inbound `X-Forwarded-*` headers
- allow the `/api/v1/auth/refresh` and `/api/v1/auth/logout` responses to set cookies

Set these backend environment values:

```text
NODE_ENV=production
TRUST_PROXY=true
COOKIE_SECURE=true
```

In production, every request is HTTPS-checked. A plain HTTP request to a direct Node listener or a reverse-proxy loop that does not supply `x-forwarded-proto=https` returns:

```json
{
  "status": "failed",
  "responseCode": "108",
  "responseData": "",
  "responseMessage": "HTTPS is required."
}
```

HTTP status: `426 Upgrade Required`.

## 2. MariaDB setup and QA seeding

Open MariaDB/MySQL CLI using the Hostinger database administrator account.

### Create database

```sql
CREATE DATABASE IF NOT EXISTS YOUR_DATABASE_NAME
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
```

### Create application account

Replace the staging password before running:

```sql
CREATE USER IF NOT EXISTS 'sandy_paws_app'@'localhost'
  IDENTIFIED BY 'REPLACE_WITH_UNIQUE_STAGING_PASSWORD';

GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, SHOW VIEW
  ON YOUR_DATABASE_NAME.*
  TO 'sandy_paws_app'@'localhost';

FLUSH PRIVILEGES;
```

If Node.js connects through a Hostinger hostname rather than `localhost`, create the matching host account, for example:

```sql
CREATE USER IF NOT EXISTS 'sandy_paws_app'@'127.0.0.1'
  IDENTIFIED BY 'REPLACE_WITH_UNIQUE_STAGING_PASSWORD';

GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, SHOW VIEW
  ON YOUR_DATABASE_NAME.*
  TO 'sandy_paws_app'@'127.0.0.1';
```

### Import schema and migrations

From the repository root, run from the server shell:

```bash
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/01_mysql_ddl.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/02_mysql_seed.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/02b_mysql_petname_migration.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/03_mysql_views.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/04_mysql_procedures.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/05_mysql_triggers.sql
mysql -u root -p YOUR_DATABASE_NAME < database/mysql/06_mysql_users_active.sql
```

Do not rerun `01_mysql_ddl.sql` against a database that already has the tables unless the deployment intentionally starts from a clean database.

Verify:

```sql
USE YOUR_DATABASE_NAME;

SELECT COUNT(*) AS table_count
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'YOUR_DATABASE_NAME';

SHOW FULL TABLES;

SELECT ROUTINE_TYPE, ROUTINE_NAME
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = 'YOUR_DATABASE_NAME';

SHOW TRIGGERS;

DESCRIBE Users;
```

The database must contain `Users.IsActive` and the existing Phase 1 tables/views/procedures/triggers. The `06_mysql_users_active.sql` migration also drops the former `RefreshSessions` table if it exists.

### Seed QA users and booking

Create `backend/.env` from `backend/.env.production.example`, set the real staging DB values and three unique QA account passwords, then run:

```bash
cd backend
npm ci
npm run build
npm run seed:qa
```

Set these additional variables in the private `backend/.env` before running the seed:

```dotenv
QA_ACCOUNTS_PASSWORD=<unique-qa-accounts-password>
QA_OPERATIONS_PASSWORD=<unique-qa-operations-password>
QA_DISABLED_PASSWORD=<unique-qa-disabled-user-password>
```

The seed script creates or updates:

| Role | Email | Password | Active |
|---|---|---|---|
| Accounts | `accounts@sandypaws.qa` | `QA_ACCOUNTS_PASSWORD` from private `.env` | Yes |
| Operations | `operations@sandypaws.qa` | `QA_OPERATIONS_PASSWORD` from private `.env` | Yes |
| Disabled | `disabled@sandypaws.qa` | `QA_DISABLED_PASSWORD` from private `.env` | No |

It also creates:

- one QA client
- one Export Pre-Booking
- one Post-Booking in `AwaitingDownPayment`
- the required approval metadata
- a queued `Payment confirmation` task assigned to the Accounts team

The script prints the exact `booking_id`:

```text
booking_id=<PostBookingId>
```

Record that value in `SandyPaws_Production.postman_environment.json`.

Verify manually:

```sql
USE YOUR_DATABASE_NAME;

SELECT UserId,Email,Role,IsActive
FROM Users
WHERE Email IN (
  'accounts@sandypaws.qa',
  'operations@sandypaws.qa',
  'disabled@sandypaws.qa'
);

SELECT PostBookingId,WorkflowStatus,
       ApprovedByUserId,ApprovedAt,
       DownPaymentConfirmedByUserId,DownPaymentConfirmedAt
FROM PostBookings
WHERE WorkflowStatus='AwaitingDownPayment';
```

The payment confirmation case must have `DownPaymentConfirmedByUserId` and `DownPaymentConfirmedAt` both `NULL`.

### Optional SQL-only reseeding

The supported repeatable seed is `npm run seed:qa`, because it generates Argon2 password hashes. Do not insert plaintext passwords into `Users.PasswordHash`.

## 3. Backend deployment

### Production environment file

Copy the safe template:

```bash
cd backend
cp .env.production.example .env
chmod 600 .env
```

Set actual values:

```dotenv
PORT=4000
NODE_ENV=production
TRUST_PROXY=true

DB_SERVER=127.0.0.1
DB_PORT=3306
DB_DATABASE=YOUR_DATABASE_NAME
DB_USER=sandy_paws_app
DB_PASSWORD=<unique-staging-db-password>

JWT_SECRET=<base64-32-byte-random-key>
JWT_ISSUER=sandypaws-crm
JWT_AUDIENCE=sandypaws-crm-api

COOKIE_SECURE=true
HTTPS_KEY_PATH=
HTTPS_CERT_PATH=
```

Generate JWT key material:

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('base64'))"
```

The generated key must be identical on every backend Node.js instance. Store it in Hostinger's environment variable UI or secrets file. Do not commit it.

### Install/build/run

On the server:

```bash
cd backend
npm ci
npm run build
npm prune --omit=dev
npm start
```

Do not set `JWT_EXPIRES_IN`; the source fixes the access lifetime to 900 seconds.

For PM2 from repository root:

```bash
npm install --global pm2
pm2 start ecosystem.config.cjs --env production
pm2 save
pm2 startup
```

For Hostinger Node.js App Selector:

- Application mode: Production
- Working directory: `/path/to/repository/backend`
- Startup command: `npm start`
- Node.js version: 22.x
- Port: use the Hostinger-assigned/forwarded port or set `PORT=4000` consistently
- Environment variables: copy every key from `backend/.env.production.example`
- Restart policy: enabled

### Health verification

With the HTTPS reverse proxy active:

```bash
curl -i https://<hostinger-demo-domain>/api/health
```

Expected:

```json
{
  "status": "success",
  "responseCode": "000",
  "responseData": { "status": "ok" },
  "responseMessage": "Request completed successfully"
}
```

Plain HTTP test:

```bash
curl -i http://<hostinger-demo-domain>/api/health
```

Direct plain HTTP or a proxy loop with no HTTPS header must return HTTP `426` and `responseCode: "108"`.

Behind HTTPS, test database connectivity:

```bash
curl -i -H 'X-Forwarded-Proto: https' \
  https://<hostinger-demo-domain>/api/v1/postbookings/catalogs
```

This should first return `401` without an access JWT, not a database error.

PM2 status:

```bash
pm2 status
pm2 logs sandypaws-api --lines 100
```

## 4. Frontend build and hosting

The frontend does not need a build-time API URL variable. Its HTTP client uses relative `/api/v1/...` URLs.

Build:

```bash
cd frontend
npm ci
npm run build
```

Output:

```text
frontend/dist/
```

Upload `frontend/dist/` contents to the public web root or the Hostinger demo-domain public directory.

Copy `frontend/.htaccess` into the deployed root as `.htaccess`:

```bash
cp frontend/.htaccess /path/to/public_html/.htaccess
```

The file provides:

- SPA fallback to `index.html`
- existing-file handling
- basic security headers

For Hostinger LiteSpeed/Apache, configure `/api/*` as the only reverse-proxy route. This is preferred over separate frontend/backend origins.

Nginx equivalent:

```nginx
location /api/ {
    proxy_pass http://127.0.0.1:4000;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto https;
}

location / {
    try_files $uri $uri/ /index.html;
}
```

Apache/LiteSpeed reverse-proxy equivalent, only if `mod_proxy` is available:

```apache
RewriteEngine On

RewriteRule ^api/(.*)$ http://127.0.0.1:4000/api/$1 [P,L]

RewriteCond %{REQUEST_FILENAME} -f [OR]
RewriteCond %{REQUEST_FILENAME} -d
RewriteRule ^ - [L]

RewriteRule ^ index.html [L]
```

Do not enable cross-origin localhost:4000 in the frontend unless the backend CORS middleware is changed. It is not currently configured for arbitrary external origins. Use same-origin reverse proxy routing.

Keep the frontend staged:

- verify `/api/health`
- verify login
- do not announce the frontend URL to the manager until access is approved

## 5. Postman production environment

Import:

- `docs/SandyPaws-CRM.postman_collection.json`
- `docs/SandyPaws_Production.postman_environment.json`

Populate the production environment after deployment:

| Variable | Value |
|---|---|
| `base_url` | `https://<hostinger-demo-domain>` |
| `accounts_email` | `accounts@sandypaws.qa` |
| `accounts_password` | The `QA_ACCOUNTS_PASSWORD` value from private `backend/.env` |
| `operations_email` | `operations@sandypaws.qa` |
| `operations_password` | The `QA_OPERATIONS_PASSWORD` value from private `backend/.env` |
| `disabled_email` | `disabled@sandypaws.qa` |
| `disabled_password` | The `QA_DISABLED_PASSWORD` value from private `backend/.env` |
| `booking_id` | output of `npm run seed:qa` |

Clear token variables before handover:

- `access_token`
- `accounts_access_token`
- `operations_access_token`

Enable Postman's cookie jar. The refresh cookie is HttpOnly and will be managed by Postman, not stored in an environment variable.

Pre-handover run order:

1. Accounts login -> `200`, success envelope, 900 seconds, `no-store`
2. Operations login -> `200`
3. Wrong password -> `401`
4. Unknown email -> `401`
5. Disabled account -> `401`
6. `/auth/me` with Accounts token -> `200`
7. Protected route with missing token -> `401`
8. Protected route with invalid token -> `401`
9. Refresh -> `200`, new token, 900 seconds
10. Accounts payment confirmation -> `200`
11. Operations payment confirmation -> `403`
12. Logout -> `200`
13. Refresh after logout -> `401`

For payment testing, reset the QA case to `AwaitingDownPayment` by rerunning `npm run seed:qa`. The script resets that case and removes down-payment confirmation fields.

The committed Postman environment is a template: its credentials and token variables are blank. Populate the QA passwords from the private server `.env` only in the local Postman environment copy used for the manager test. Do not commit or distribute a filled environment file.

## 6. Hostinger troubleshooting

### HTTP 426 loop

Check:

- `NODE_ENV=production`
- `TRUST_PROXY=true`
- proxy sends `X-Forwarded-Proto: https`
- no direct `http://` Health URL is being used
- no proxy adds conflicting forwarded-proto values

Use `curl -H 'X-Forwarded-Proto: https' https://<domain>/api/health` to isolate header behavior.

### Refresh cookie not stored

Confirm:

- browser/Postman uses `https://` origin
- `COOKIE_SECURE=true`
- frontend and API share the same registrable domain
- API route is `/api/v1/auth/refresh`
- cookie path is `/api/v1/auth`
- proxy or reverse proxy passes `Set-Cookie`

The cookie cannot be read by JavaScript by design.

### CORS/SameSite

The frontend and API should use one HTTPS origin. Cross-origin frontend/backend setup is not guaranteed because the current CORS middleware uses `origin: false`. Do not add production secrets or an API hostname to Vite as the sole fix.

### MariaDB connection denied

Verify:

- `DB_HOST`/`DB_SERVER` is reachable from Node
- `DB_PORT=3306`
- `DB_DATABASE` matches the exact database name assigned in Hostinger hPanel
- app account Host is `localhost`, `127.0.0.1`, or the actual Hostinger hostname
- privileges include `EXECUTE` for stored procedures

The pool uses `utf8mb4`, named placeholders, 10 connections, and a 10-second connect timeout. Use no more than the Hostinger plan's database connection limit.

### Stored procedure/view errors

Check imports and privileges:

```sql
SELECT ROUTINE_TYPE,ROUTINE_NAME
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA='YOUR_DATABASE_NAME';

SHOW FULL TABLES
WHERE Table_type='VIEW';
```

If a view/procedure is missing, rerun only the missing migration file and verify definer rights.

### PM2 or Hostinger App Selector

- PM2: use `ecosystem.config.cjs`
- App Selector: use `npm start`
- Always run `npm run build` before starting `server.js` or `dist/server.js`
- Keep `dist/` as the runtime backend output
