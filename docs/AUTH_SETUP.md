# CampusKart authentication setup

CampusKart uses Clerk for identity and the Hono/Neon server for CampusKart authorization. A valid Clerk session is necessary but not sufficient: the signed-in Clerk user must also have an `active` row in the server-owned `campus_accounts` table.

## Server

1. Copy `server/.env.example` to `server/.env` and set the Clerk values and pooled Neon `DATABASE_URL`. Never commit `server/.env`.
2. Apply [`server/src/db/schema.sql`](../server/src/db/schema.sql) to the Neon database.
3. Insert approved accounts through an administrator-controlled process. Example shape:

```sql
INSERT INTO campus_accounts (clerk_user_id, role, status, display_name)
VALUES ('user_...', 'staff', 'active', 'Approved staff member');
```

4. Run the API with `npm run dev` from `server/`.

`GET /api/v1/me` requires a Clerk bearer token. It returns the account role only when the account is active; missing, pending, suspended, and deactivated accounts receive the same `403` response.

## Flutter

Provide only public runtime configuration to the app:

```powershell
flutter run --dart-define=CLERK_PUBLISHABLE_KEY=pk_test_... --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

On Windows local development, this repository also includes a launcher that reads the publishable key from the existing ignored `server/.env` without storing it in Flutter source:

```powershell
.\tool\run_flutter_dev.ps1
```

Use `-ApiBaseUrl http://127.0.0.1:3000/api/v1` for a desktop target. Android emulators use `10.0.2.2` to reach the host machine.

The app signs in with Clerk, obtains a refreshed session token, calls `/api/v1/me`, and opens the workspace returned for an active server-approved `staff`, `supplier`, or `administrator` account. No Clerk secret or Neon connection string belongs in Flutter.

## Verification boundary

Without real Clerk instance configuration, authorized-party configuration, Neon credentials, and an approved account row, local builds can verify code paths only. They cannot prove a real authenticated sign-in or production authorization decision.
