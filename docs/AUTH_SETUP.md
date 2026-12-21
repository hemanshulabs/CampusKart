# CampusKart authentication setup

CampusKart uses Clerk for identity and the Hono/Neon server for CampusKart authorization. A valid Clerk session is necessary but not sufficient: the signed-in Clerk user must also have an `active` row in the server-owned `campus_accounts` table.

## Server

1. Copy `server/.env.example` to `server/.env` and set the Clerk values and pooled Neon `DATABASE_URL`. Never commit `server/.env`.
2. From `server/`, run `npm run db:migrate` against the approved Neon target. This atomically applies the base schema plus order/payment functions and optional payment/push tables; applying only `schema.sql` is insufficient.
3. Staff/suppliers register and verify email inside the app, request pending access, then receive administrator approval. The initial administrator must be provisioned through an owner-controlled process; administrator registration is not public. Bootstrap example shape:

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

For a debug build with a Clerk test key, optionally supply `DEMO_STAFF_EMAIL`, `DEMO_SUPPLIER_EMAIL`, `DEMO_SUPPLIER2_EMAIL` and `DEMO_ADMIN_EMAIL` using a local `--dart-define-from-file` JSON file. These addresses are visible in the APK. Only use demo addresses. Never include passwords, service keys or tokens. The email field accepts `staff`, `supplier`, `supplier2`, `admin` or those names followed by `@demo.test` when configured. Full Clerk addresses still work. Clerk verifies the password and any required email code. The server determines access and roles.

Without real Clerk instance configuration, authorized-party configuration, Neon credentials, and an approved account row, local builds can verify code paths only. They cannot prove a real authenticated sign-in or production authorization decision.

## Isolated backend integration tests

Use a disposable Neon branch/database that is separate from the application database. From `server/`, set `CAMPUSKART_TEST_DATABASE_URL` to that database and run `npm test`. The concurrency test applies the schema and order placement function to this test database, creates temporary staff/cart/product fixtures, sends simultaneous checkouts, and removes its fixtures. It checks that only one checkout succeeds, stock stays nonnegative, an idempotent retry returns the original order, and a partly unavailable basket changes no stock.

For Clerk route verification, also supply `CLERK_PUBLISHABLE_KEY`, `CLERK_SECRET_KEY`, optional `CLERK_AUTHORIZED_PARTIES`, and fresh `CAMPUSKART_TEST_STAFF_TOKEN`, `CAMPUSKART_TEST_SUPPLIER_TOKEN`, and `CAMPUSKART_TEST_ADMIN_TOKEN`. These must be short-lived JWTs from three distinct Clerk test users with no existing rows in the disposable database. The test creates their active server accounts, exercises `/me` and role-protected endpoints, verifies suspension, then removes the accounts. Keep tokens out of source control and shell history. The suite reports these tests as skipped when the dedicated test configuration is absent.

Apply the new `order_placement.sql` function through `npm run db:migrate` before deploying API code that calls it; deployment and migration to staging or production require their normal approval and validation.

The staff support flow also requires the `support_requests` table in `src/db/schema.sql`. Apply the updated schema to the approved target before deploying an app or API build that uses `/api/v1/support`. A working support response process and college-approved hours are still required before production use.
