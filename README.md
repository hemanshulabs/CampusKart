# CampusKart

CampusKart is a proposed private shopping app for authorized K. K. Wagh College staff. Staff will be able to browse campus products, search and filter the catalog, place orders, and track order history. Suppliers will maintain product prices and stock; administrators will manage users, suppliers, catalog, orders, and payments.

This repository contains a **Flutter Android app** and a **Hono/Node.js API** integrated for Clerk session verification and Neon Postgres. The app includes server-owned role routing for staff, supplier, and administrator workspaces, protected catalog/cart/order flows, supplier fulfillment, administrator management, and in-app notifications. Clerk and Neon credentials must be configured before protected API and database readiness routes can work. The full screen list and implementation status are in [`docs/SCREENS.md`](docs/SCREENS.md).

## Setup

Required: Flutter stable with Dart 3.11 or later, Android Studio/Android SDK, and accepted Android SDK licenses.

```powershell
flutter doctor
flutter pub get
flutter devices
```

### Run Android against staging

The college demo uses the deployed Cloudflare Worker. No local API server is needed. Run the following in PowerShell from the repository root with Node.js 20+, the server dependencies installed (`npm ci --prefix server`), and the matching Clerk publishable key in the ignored `server/.env` file.

```powershell
$pk = node -e "console.log(require('./server/node_modules/dotenv').parse(require('fs').readFileSync('server/.env')).CLERK_PUBLISHABLE_KEY)"
if ($pk -notlike 'pk_test_*') { throw 'Set CLERK_PUBLISHABLE_KEY in server/.env for staging.' }
$api = 'https://campuskart-api-staging.campuskart-api.workers.dev/api/v1'
$demo = Join-Path $env:LOCALAPPDATA 'CampusKart\Demo-20261221\demo-emails.json'
$defines = @("--dart-define=CLERK_PUBLISHABLE_KEY=$pk", "--dart-define=API_BASE_URL=$api")
if (Test-Path -LiteralPath $demo) { $defines += "--dart-define-from-file=$demo" }
flutter run @defines
```

The optional [demo email file](docs/AUTH_SETUP.md) enables the four login shortcuts. Without it, use full email addresses. Build a staging debug APK in the same shell with `flutter build apk --debug @defines`. Use `flutter devices` to see connected Android devices and emulators. Release builds require a project-owned signing configuration; see [`docs/ANDROID_RELEASE.md`](docs/ANDROID_RELEASE.md).

Build the release APK with the ignored server environment's Clerk publishable key and the selected API server:

```powershell
.\tool\build_release.ps1 -ApiBaseUrl https://campuskart-api-staging.campuskart-api.workers.dev/api/v1 -BuildNumber 2
```

The output is `build/app/outputs/flutter-apk/app-release.apk`. Only the Clerk publishable key and API URL are passed to Flutter; Clerk secret keys and the Neon connection string remain server-only.

## Local API setup

Required: Node.js 20 or later and npm. Clerk application keys and a Neon Postgres connection string are required to enable protected identity and database readiness routes.

```powershell
cd server
npm ci
npm run dev
```

The API listens on `127.0.0.1:3000` by default. Copy `.env.example` to `.env` and fill in the Clerk and Neon values. `GET /api/v1/health` checks liveness; `GET /api/v1/health/ready` checks Neon connectivity; `GET /api/v1/me` requires a verified Clerk session. Configure `CLERK_AUTHORIZED_PARTIES` for the native application according to the Clerk instance setup. All Clerk and Neon packages and secret credentials are kept in the server project; never place them in Flutter. Server-owned role authorization is implemented, but the staging demo does not enforce the campus network restriction.

## Continuous integration

The GitHub Actions workflow at [`.github/workflows/ci.yml`](.github/workflows/ci.yml) checks Dart formatting, Flutter analysis and widget tests, an Android debug APK build, plus API typecheck, tests, and build. It runs on pushes and pull requests without application secrets. Its database concurrency and authenticated Clerk tests skip until a separate disposable Neon database and fresh test tokens are configured; see [`docs/AUTH_SETUP.md`](docs/AUTH_SETUP.md). A passing CI run does not establish production authentication or database behavior.

## Operations

The code-side monitoring, backup/restore, support, incident, and release baseline is in [`docs/OPERATIONS_RUNBOOK.md`](docs/OPERATIONS_RUNBOOK.md). It deliberately leaves production owners, backup storage, alert routes, and recovery credentials to the college-approved deployment process.

## Project map

- `lib/main.dart` — Flutter app entry point.
- `lib/features/auth/` — splash, shared sign-in, server-owned role routing, and access information screens.
- `android/` — generated native Android host project.
- `server/` — Hono API, Clerk verification, Neon-backed domain routes, role authorization, and database migrations.
- `docs/TODO.md` — phased implementation plan and acceptance criteria.
- `docs/SCREENS.md` — full screen inventory, design direction, and implementation status.
- `AGENTS.md` — repository-specific contributor instructions.

## Access and deployment intent

The working account policy is invitation-only Clerk access. A designated administrator verifies staff against a college-maintained active staff roster; a college email/domain alone does not grant access. Supplier accounts are separately approved and invited. API roles must come from server-owned data and be enforced by the backend.

The working campus-access policy requires every authenticated CampusKart API request to come through the college staff network or an approved college VPN, for staff, suppliers, and administrators. Off-campus staff without the approved VPN cannot browse the catalog or place orders; orders cannot be placed offline. A local cart can remain on the device, but prices and stock must be revalidated before checkout. College IT must supply and approve the network ranges and hosting gateway policy before production. Do not trust client-supplied IP-forwarding headers. A private store listing or Android UI check alone cannot restrict access. Do not put secrets or staff personal data in the client app or repository.

The working MVP fulfillment policy is campus pickup at one administrator-configured collection point, on college working days from 09:00 to 16:00, with a 13:00 same-day cutoff. Orders after cutoff move to the next working day. Substitutions require staff approval; cancellation after supplier acceptance requires review. Supplier-unavailable or incorrectly fulfilled items may be reviewed for refund through the payment method approved for CampusKart. The working payment plan is pay-at-pickup, with payment status recorded for admin reconciliation and no card collection in the app.

Suppliers are approved and invited by an administrator. Their catalog and price changes require review before publication; approved suppliers manage only their own products and stock. Privileged, catalog, order, and payment changes are recorded in an append-only audit trail without credentials or payment secrets. The preferred hosting target is a college-managed private Node.js service behind the approved campus/VPN network gateway. Planning defaults still require college approval for actual operations, infrastructure, privacy/retention, support, backup, payment, and accessibility before production.
