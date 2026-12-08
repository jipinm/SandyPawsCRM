# Phase 1 Implementation

## Implemented scope

- Cookie-based JWT authentication with protected API routes
- Database-backed dashboard using `dbo.usp_GetDashboard` and dashboard views
- Database-backed pre-booking list and client/pet/vaccine persistence
- Safe development login seeding
- Single-domain `/api/v1` API routing configuration

## Database

The implementation uses the existing `SandyPawsCRM` database and reuses:

- `dbo.Clients`
- `dbo.PreBookings`
- `dbo.Pets`
- `dbo.BreedVaccines`
- `dbo.PetVaccinations`
- `dbo.PostBookings`
- `dbo.usp_CreatePreBooking`
- `dbo.usp_GetDashboard`

One additive migration is included:

- `backend/migrations/004_phase1_pet_name.sql`

The migration adds optional `dbo.Pets.PetName` because the original pre-booking wireframe supports a pet name while the supplied base schema did not contain it. It also updates `usp_CreatePreBooking` to accept `petName` in `@PetsJson`.

The SQL scripts do not truncate, drop, or reset existing tables.

## Local setup

1. Install dependencies:
   - `cd backend && npm install`
   - `cd frontend && npm install`
2. Copy `backend/.env.example` to `backend/.env` and configure SQL Server settings.
3. Apply `backend/migrations/004_phase1_pet_name.sql`.
4. Apply `backend/scripts/seed-dev-data.sql`.
5. Run `cd backend && npm run seed:dev`.
6. Start API: `npm run dev`.
7. Start frontend: `cd frontend && npm run dev`.

The current local SQL instance is `localhost\MSSQLSERVER02`. The backend uses Windows ODBC authentication and the `ODBC Driver 18 for SQL Server`.

## API

All endpoints are under `/api/v1`.

| Method | Endpoint | Access | Purpose |
|---|---|---|---|
| POST | `/auth/login` | Public | Login with email/password |
| GET | `/auth/me` | Authenticated | Current session |
| POST | `/auth/logout` | Authenticated | Clear session cookie |
| GET | `/dashboard` | Authenticated | Database dashboard result sets |
| GET | `/prebookings/catalogs` | Authenticated | Breeds, vaccines, breed-vaccine mappings |
| GET | `/prebookings` | Authenticated | Pre-booking pipeline and pet records |
| POST | `/prebookings` | Authenticated | Create client, pre-booking, pets, and vaccinations |

## Authentication

Passwords are bcrypt-hashed in `dbo.Users`. The API signs a short-lived JWT and stores it in an HTTP-only, same-site cookie. Protected routes verify the JWT server-side; frontend route hiding is not considered authorization.

## Deployment

The frontend and API are configured for one domain:

- Frontend: `/`
- API: `/api/v1`

Production should use HTTPS, set `COOKIE_SECURE=true`, and replace `JWT_SECRET` and SQL credentials with environment-managed secrets.
