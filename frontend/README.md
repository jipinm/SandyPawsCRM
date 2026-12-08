# Sandypaws CRM

The `/frontend` application uses the `/backend` API for authentication, dashboard data,
Pre-Booking records, and Post-Booking cases. Catalogs, staff, agents, holidays, and workflow
records are loaded from the existing `SandyPawsCRM` database; this frontend does not use mock
business records.

Post-Booking intake approval and down-payment confirmation use the existing database procedures.
Journey, MOCCAE, check-in, receiver, and task changes are saved through the Post-Booking API against
the current database schema. Intake-return and payment-request actions are not offered because the
existing schema does not persist those workflows.

## Run it

Requires Node.js 18 or newer.

```bash
npm install
npm run dev       # http://localhost:5173
npm run build     # production build into dist/
npm run preview   # serve that build
```

The Vite development server proxies `/api` requests to `http://127.0.0.1:4000`. Start the backend
with its configured database connection before signing in. Use an account already registered in
the database; demo credentials are not supplied by the application.

Inter loads from Google Fonts, with a system font as fallback when offline.
