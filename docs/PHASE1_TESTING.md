# Phase 1 Testing

## Automated checks

- Backend: `npm run build`
- Frontend: `npm run build`
- API health: `GET /api/health`

## Manual smoke checks

1. Open the login page.
2. Login with an authorised database user.
3. Confirm `/dashboard` shows database-backed tile values.
4. Open Pre-Booking.
5. Create an Import pre-booking with a client and pet.
6. Confirm the saved row appears in the Pre-Booking list.
7. Logout and confirm protected API calls require authentication.

No destructive database tests were used. The development seed is insert-if-not-exists and master catalog data uses `MERGE` only.
