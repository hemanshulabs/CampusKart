# CampusKart implementation TODO

## Product definition

CampusKart is an internal K. K. Wagh College marketplace for authorized staff purchasing items for use within campus. Product groups: vegetables, fruits, groceries, stationery, office supplies, and beverages. Suppliers manage their own products, prices, and stock. Administrators manage users, suppliers, products, orders, and payment records. Staff can search, cart, order, track fulfillment, and review order history.

## Status key

- `[x]` exists and was checked at the stated level.
- `[ ]` not implemented or not yet verified.
- App shells, folder scaffolds, and local demo behavior do not count as implemented product features.

## College project completion target

- [ ] **Razorpay Test Mode — pending PAN card.** The integration code is in place. Account setup and live test transactions are on hold until the PAN card is available. Use pay at pickup for the college demo in the meantime.

- [x] Hide automatic back arrows on staff Home, administrator Order Oversight, and Supplier orders dashboards while retaining back navigation on child screens; widget tests check each dashboard above an existing route.

Finish a working Android demo with configured test Clerk/Neon accounts, server-checked staff/supplier/admin access, the main shopping and management flows, focused tests, and a reproducible APK. The owner has now added Razorpay test payments and Android FCM notifications to the college-demo scope. Formal college approvals, production signing, rate limiting and production infrastructure remain follow-up work outside this project target. Keep basic role enforcement and secrets on the server.

## Supplier product image upload (2026-12-21)

- [x] Added `POST /api/v1/supplier/products/image` backed by Neon Object Storage (S3-compatible path-style `PUT` signed with Web Crypto AWS SigV4 — zero extra server packages). Enforces supplier role, organization assignment, JPEG/PNG/WebP MIME + magic-byte validation, 5 MB limit, and server-owned object keys under `products/<supplierId>/`.
- [x] Added Android gallery/camera photo picker and preview via `image_picker` in Add Product and Edit Product (removed the manual image URL input field), uploading through the authenticated API and disabling Save while uploading. No storage credentials or vendor names appear in Flutter.
- [x] Verified server typecheck and **58/58** server tests (2 live integrations skipped), Dart formatting, `flutter analyze`, and **15/15** updated supplier Add/Edit/image-field Flutter tests.
- [x] Verified live Neon Object Storage bucket `campuskart` on branch `br-lucky-shadow-bi7fiq96` (`ap-southeast-1`): added `NEON_STORAGE_BUCKET=campuskart` to ignored `server/.env`, ran live SigV4 `PUT` upload, confirmed unauthenticated public read (`200 image/png`), and cleaned up with `DELETE` (`204`).
- [x] Uploaded all 11 staging Worker secrets (including `AWS_ENDPOINT_URL_S3`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_REGION`, and `NEON_STORAGE_BUCKET`) and deployed `campuskart-api-staging` version `3218b653-0639-4f0c-b912-26d7b9719f62`.
- [x] Updated staff product browsing to a 2-column grid card layout (`StaffProductGridCard`) on Home and Discovery with shared `ProductImage` loading/error/empty handling (also reused in basket thumbnails), uncropped hero preview on Product Details (`BoxFit.contain`), and a tappable dark full-screen pinch-to-zoom viewer (`ProductImageViewerScreen`).
- [ ] Verify live supplier gallery/camera photo upload and staff grid/full-screen product photos on an Android device.

## Supplier-led fulfillment (2026-12-21)

- [x] Provisioned a second Clerk demo supplier with a separate active organization in Neon. Verified staging denied pending access, then returned separate inventory and order lists after approval. Supplier 2 could not read Supplier 1's order or history or access admin accounts.
- [ ] Populate both suppliers' catalogs and verify mixed checkout on Android. The new supplier starts with no products.

- [x] Migrated three prior demo orders and deployed staging Worker e78a0050-33f0-47fc-8231-20c042e7ab23. Verified supplier acceptance, preparation and readiness, staff/admin progress, blocked out-of-scope changes, required collection confirmation, audited admin cancellation and restocking through live API calls. One cancelled test order remains.
- [x] Tested mixed supplier decisions, rejection reasons, subtotals, partial collection, duplicate rejection, invalid transitions and payment completion with isolated PostgreSQL fixtures in `server/test/fulfillment.sql`. Run only on a migrated disposable database. The fixture transaction rolls back.
- [x] Added visible-screen refresh every 15 seconds, supplier actions, staff tracking, dashboard alerts and per-supplier admin overrides. Flutter passed 241 tests. Server passed 53 with two integration tests skipped. The debug APK was installed and launched.
- [ ] Walk through mixed-supplier pickup with two real supplier sessions on Android and verify staff push delivery. Supplier and administrator alerts are foreground dashboard updates only. Online payment setup remains on hold for PAN.

## Replacement demo environment (2026-12-21)

- [x] Reset the three demo passwords and verified that Clerk accepted each password and requested new-device email verification. The sign-in screen now handles Clerk's client-trust challenge. Debug builds using Clerk test keys can resolve short identifiers from optional public build settings. Aliases grant no access on their own.
- [ ] Complete the email code prompt on the phone and verify each dashboard. Password acceptance alone does not prove a completed sign-in.

- [x] Applied the combined migration to an empty Neon database. Verified 15 tables, both order and payment functions, three active demo roles, one active supplier organization and six starter categories. No historical data was imported.
- [x] Updated Clerk backend to 3.41.0 for 3072-bit signing keys. Development bearer requests without cookies or Origin can omit azp. Present parties still require allowlist membership when configured. Production Worker validation is unchanged.
- [x] Deployed staging Worker version `9c14a0a5-5340-43e8-837b-9e91a32f4797` with five secrets. Health and readiness returned 200. Verified Clerk-issued development sessions for all three roles, cross-role 403s and 401 for anonymous requests and missing-party tokens sent with Origin or cookies.
- [x] Published a demo notebook using supplier and administrator APIs. Local and staging checkouts each reserved two units, returned the same order on retry and restored stock from 10 to 12 on cancellation. Two cancelled demo orders remain for audit.
- [x] Built the debug APK and checked the embedded staging URL and public key. Installed on a Motorola Edge 70 Fusion and confirmed Android started the activity and the process stayed running.
- [ ] Verify visible screens, new-device email codes and all three Android sign-ins on a device. Backend session tests do not exercise the Android sign-in UI.

## Firebase demo setup (2026-12-21)

- [x] Request Android notification permission after the first approved staff Home frame. Keep manual retry in Notifications and avoid repeated automatic requests. Tests with a simulated messaging adapter cover grant, denial, retry, account switching and an existing grant. The connected phone already granted permission, so the first-run system dialog still needs a fresh-device check.

- [x] Registered the Android package in the owner's Firebase project. Configured the ignored Android file, local server environment and staging Worker secret. The dedicated sender has only `cloudmessaging.messages.create`. Local configuration checks and an FCM HTTP v1 validation-only request passed.
- [x] Built and installed the Firebase-enabled debug APK on the Motorola Edge 70 Fusion. Android logged successful Firebase initialization. All five Flutter push tests and six server push tests passed. The staging device endpoint rejected a missing token for staff (400) and blocked supplier and administrator sessions (403).
- [ ] Verify staff opt-in and delivery of an order update on the phone. At setup, Android permission was off and no devices were registered. A validation-only request sends no notification.

## College demo Phase 3 implementation (2026-12-20, local only)

All 234 Flutter tests passed. Flutter analysis, formatting, TypeScript checking, server compilation and a plain Android debug APK build passed. Server tests passed 53 and skipped two live integrations. The debug build used no Firebase file, Clerk key or staging API override. No device installation, provider delivery, release signing, database migration or deployment was performed.

- [x] Test staff-only registration and removal, rotation ownership, generic FCM payloads, delivery failure handling and unregistered-device cleanup with mocked SQL and provider responses.

- [x] Handle a notification that launches the app, background taps and foreground updates. Queue a launch tap until staff approval and load order details only from the authenticated inbox. Simulated events cover staff attachment and logout.
- [x] Exercise permission denial and revocation, token rotation, failed registration retry, overlapping logout and account changes with a fake Android messaging adapter and HTTP client.
- [x] Check local settings with `npm run push:check`. The Firebase Android file and server service account are absent. Keep setup, database migration and deployment deferred.
- [ ] Verify delivery on a Google Play services Android device after final configuration. Test foreground updates, both tap paths, role restrictions, registration, refresh, permission changes, logout and account switching. See [integration setup](INTEGRATIONS_SETUP.md).

## College demo Phase 2 implementation (2026-12-20, local only)

All 228 Flutter tests passed. Flutter analysis, Dart formatting, TypeScript checking and the server build passed. The server suite passed 51 tests and skipped the two live integrations. Payment tests used simulated responses and no migration or deployment ran.

- [x] Check Razorpay test mode on the server and Android. Validate currency and amount before native checkout. Handle failure, cancellation, processing and retry without trusting a client receipt.
- [x] Exercise signed capture and full-refund webhooks, lost callbacks, mismatched provider records and pending attempts with mocked provider and database responses. Show refund review for cancelled paid Razorpay orders.
- [x] Add an offline configuration check using `npm run payments:check` in `server/`. It reported missing settings locally and passed with temporary fixtures.
- [ ] At final rollout only, configure test keys, automatic capture, webhook secret and subscriptions. Apply the combined migration and deploy the matching server. Verify Android checkout, callback recovery, duplicate delivery and dashboard full refund against Razorpay Test Mode. See [integration setup](INTEGRATIONS_SETUP.md).

## College demo Phase 1 implementation (2026-12-20, local only)

Local checks passed for Dart formatting, Flutter analysis, all 220 Flutter tests, TypeScript type checking and the server build. The server suite passed 46 tests and skipped the two live integration tests. Older counts below are historical.

- [x] Repair payment screen expectations and check verification, retry and narrow layout with the fake gateway.
- [x] Add Administrator tools → Support requests. Administrators can review an order complaint and publish a resolution once. Staff see the reply after refreshing Help & Support. Local widget tests cover errors, draft recovery, empty results and staff visibility. Route tests use fixture identities.
- [x] Save the campus pickup date at placement and display it across order views. Test the 13:00 cutoff, weekend rollover, year boundary, historical orders without dates and short phone layouts.
- [x] Check the schema twice in isolated in-memory PostgreSQL with synthetic data. Verified dated placement, retry, stock deduction, cancellation/restock, role-specific order queries, staff request isolation, resolution conflict and audit search. This does not test concurrent Neon sessions.
- [x] Improve profile access and connection errors, support refresh and retry states, and short-screen confirmation scrolling.
- [ ] When deployment is authorized, apply the full server migration before the matching API. Verify fresh Clerk sessions, concurrent checkout on disposable Neon and the Android staff → administrator → staff support cycle. No remote migration or deployment was performed for this pass.

## Phase 0 — Flutter and Android foundation

- [x] Generate a Flutter Android app with application ID `edu.kkwagh.campus_kart`.
- [x] Add contributor guidance and a phased project plan.
- [x] Add a Flutter Material 3 app shell.
- [x] Record the planned staff, supplier, administrator, and shared states screens in `docs/SCREENS.md`.
- [x] Select Hono with the Node.js runtime, Neon Postgres, and Clerk as the initial server stack.
- [x] Add a versioned API shell, optional Neon connection pool and readiness endpoint, Clerk session verification middleware, protected profile endpoint, environment example, and server module folders.
- [x] Verify Dart formatting, Flutter static analysis, Hono TypeScript build/typecheck, and Android debug APK build.
- [ ] Configure real Neon and Clerk environment values and verify authenticated database connectivity.
- [x] Select Cloudflare Workers as the deployment environment for the Hono API; Worker entry point and Wrangler configuration are present. Production deployment and secrets remain pending.
- [x] Add a red-background Android launcher icon based on the supplied cart PNG, scaled to fit adaptive-icon masking.
- [ ] Decide supported Android minimum version, supported device sizes, package/application ID ownership, and release signing. Working API 24 minimum and project-owned release signing configuration are implemented; the college must approve the support matrix and application ID, provide the production key, and verify a production-signed artifact.
- [x] Configure and run Dart formatting and Flutter static analysis locally.
- [x] Add automated CI checks for Flutter formatting, analysis, widget tests, Android debug build, and API typecheck/tests/build. The workflow is present; its first GitHub-hosted run still needs verification. Disposable Neon and Clerk integration tests remain a separate gate.

## Phase 1 — Confirm policy and service design

Approval-only Phase 1 items are tracked in [`PHASE1_APPROVAL_CHECKLIST.md`](PHASE1_APPROVAL_CHECKLIST.md) and remain open until the named college owners provide written approval.

- [x] Staff/supplier registration policy: applicants create an identity and verify email in the app, then request access. The server creates pending accounts, never active access or administrator roles. A designated administrator verifies staff against the college roster before activating them; verified email alone is insufficient. Suppliers require separate organization and account approval. Students, alumni, and contractors remain excluded unless the college explicitly approves them. This replaces the original invitation-only working policy for the college demo.
- [x] Define initial roles: staff can manage their own cart and orders; suppliers can manage only their own catalog/stock and assigned order fulfillment; administrators can manage users, suppliers, products, orders, and payment records. Store role/status in server-owned data and enforce it on the API, never from client claims alone.
- [x] Define deactivation: an authorized administrator disables the CampusKart account and revokes Clerk sessions when staff eligibility ends, a supplier relationship ends, or access must be removed. Preserve linked order/audit records according to the college retention policy.
- [ ] Obtain college sign-off on the working eligibility, roster owner, supplier onboarding, and deactivation policy before production access.
- [x] Decide campus access for the working policy: all authenticated CampusKart APIs are reachable only through the college staff network or a college-approved VPN. This applies to staff, suppliers, and administrators; guest/public Wi-Fi is excluded unless college IT explicitly approves it.
- [x] Define off-campus staff behavior: without the approved college VPN, the API denies catalog, account, and order access; no order can be placed offline. The device may retain a local cart, but price and stock must be revalidated on campus before checkout.
- [ ] Have college IT approve the staff-network/VPN CIDR ranges and enforce the allowlist at the hosting network gateway before production. The gateway must strip client-supplied forwarding headers; the API may trust client-IP metadata only from that gateway.
- [x] Decide MVP fulfillment: campus pickup only from one administrator-configured CampusKart collection point; no department delivery in the initial release.
- [x] Set a working service schedule of college working days, 09:00-16:00, with a 13:00 same-day order cutoff; orders after cutoff move to the next working day. Keep hours and cutoff configurable, and accept an order only after supplier stock confirmation.
- [x] Set substitution and cancellation rules: no substitutions without affirmative staff approval; staff may cancel before supplier acceptance; after acceptance, cancellation is reviewed by supplier/admin.
- [x] Set refund/support rules: supplier-unavailable or incorrectly fulfilled items are eligible for admin review and refund under the approved payment method; no refund is promised before payment processing is defined. Offer order-linked in-app support during service hours with an order reference.
- [ ] Obtain college operations/supplier approval for the collection point, actual operating hours/cutoff, pickup handoff, refund rules, and support staffing before production.
- [x] Decide supplier onboarding: invitation-only supplier accounts, enabled only after an administrator verifies the supplier organization and approves a named supplier contact.
- [x] Decide catalog/stock controls: supplier changes start pending review; approved suppliers manage only their own products, prices, and stock; administrators approve catalog publication and can suspend listings. Reject negative stock, record the updater/time, and revalidate stock when accepting an order.
- [x] Decide audit coverage: record actor, action, entity, timestamp, and changed fields for access/role changes, supplier approval, catalog/price/stock edits, order state changes, and payment reconciliation. Keep audit events append-only and omit credentials, session tokens, and card data.
- [ ] Obtain college procurement/admin and supplier approval for onboarding checks, review ownership, supplier responsibilities, and audit access before production.
- [x] Select Hono/Node.js, Neon Postgres, and Clerk for the initial backend, database, and identity provider.
- [x] Choose the working hosting target: a college-managed private Node.js container/VM behind campus network controls, accessible through staff Wi-Fi or approved VPN; keep Neon and Clerk as external services. Revisit only if college IT cannot provide the required operations and ingress controls.
- [x] Choose order notifications: an in-app order inbox plus Android push through Firebase Cloud Messaging; push content is generic and contains no order details or personal data.
- [x] Choose the college-demo payment workflow: retain pay at pickup and add optional Razorpay test checkout after order placement. Never collect card details directly. Provider capture/full refunds must be server-verified; online records cannot be manually marked paid/refunded.
- [ ] Obtain college IT approval for hosting, network ingress/VPN, push notification service, support owner, and payment/reconciliation method before production.
- [x] Set privacy baseline: store only the Clerk user reference, role/status, and data needed to fulfill orders; keep payment credentials out of CampusKart; limit staff access to their own order records; restrict supplier access to their own catalog and assigned orders.
- [x] Set operational baseline: encrypted daily database backups to a college-approved separate location; perform a restore exercise at least quarterly; on suspected compromise, block access, revoke Clerk sessions, rotate affected credentials, preserve audit evidence, and notify the designated college incident owner.
- [x] Set accessibility target: WCAG 2.2 AA for app flows, with Android screen-reader semantics, scalable text, visible focus, sufficient contrast, and touch targets designed for accessible use.
- [ ] Obtain the college-approved data retention schedule, privacy/legal review, backup location/owner, incident contact/escalation times, and accessibility review before production data is stored.

## Phase 2 — Application structure and design system

- [x] Implement in-app staff/supplier registration using Clerk email/password signup and email-code verification; authenticated registration/status endpoints provision audited pending Neon accounts, supplier organizations, and verified contact emails. Existing accounts cannot be overwritten/reactivated by registration. Applicants can retry failed submissions, restore pending status, check approval, and sign out. Existing administrator Account access and Supplier approvals screens perform approval; supplier organization approval is required before account activation. Automated tests and type/static checks cover the slice; Android device email delivery/signup and live approval round-trip remain unverified.

- [x] Draft the role-based navigation, task flows, shared states, and first-pass layouts in `docs/SCREENS.md`.
- [x] Create the initial splash, staff sign-in, and access information UI preview.
- [x] Connect shared sign-in through the server's Clerk verification flow; the app obtains a Clerk session token and checks the server-owned account before entering the approved workspace. Live sign-in still requires configured Clerk/Neon values.
- [x] Route every active server-approved role into its workspace after sign-in; users cannot select or impersonate a role in the Flutter client.
- [ ] Design and implement the remaining staff order screens; discovery, catalog, cart, checkout, confirmation, details, reorder, and tracking have server-backed slices. Help & Support shows staff their order-linked requests and administrator replies. The resolution columns require migration and live verification. Home now loads real categories and routes search/category taps into the protected catalog; fabricated delivery/offers preview sections were removed. Live authorized device verification remains pending.
- [ ] Split the app into feature-oriented presentation, domain, and data layers as data-backed features are added. Data-backed staff, supplier, administrator, auth-gate, profile, and notification screens now access the shared API through feature-local repositories. The shared API client and several domain models still live under `lib/core`; review final boundaries and live behavior before closing this broad architecture item. Staff Profile prefers the server-owned display name, keeps access status server-owned, and has a tested neutral fallback when Clerk display details are unavailable.
- [x] Define typed models for users/roles, suppliers, categories, products, inventory, carts, orders, order lines, payments, and status events. Models are kept under `lib/core` and remain separate from presentation widgets.
- [ ] Add loading, empty, error, retry, offline, and session-expired states to each flow. The authenticated session gate, staff Home/discovery catalog, Product Details, Shopping Cart, Checkout, Order History, Order Details, Order Tracking, Notifications, Help & Support, and Supplier Dashboard now distinguish offline failures, service failures, and expired sessions with separate Retry actions. The supplier queue also identifies denied access and handles failed status updates without changing the last confirmed status. Tracking checks current server status before showing cancellation. Notifications retain unread status after failed read updates and allow retry. Support preserves failed-submission drafts and disables submission during refresh. Equivalent flow-specific handling remains to be completed across the other feature screens.
- Supplier Order Details progress: explicit offline/session-expired/access-denied/service messages and Retry are implemented. Refresh is blocked during a status update, and failed updates release the button while retaining the last confirmed status. Widget tests cover recovery and failed-update retry.
- Supplier Product List progress: explicit offline/session-expired/access-denied/service messages and Retry are implemented. Search and status filters survive retry, unmatched searches have a distinct empty state, and Add product is disabled until catalog loading succeeds. Widget tests cover these cases.
- Supplier Add Product progress: category Retry clears previous failures and preserves typed fields; empty categories block submission with recovery guidance. Category loading has offline/session-expired/access-denied/service messages. Failed creation retains the draft and does not report success. Widget tests cover these cases.
- Supplier Edit Product progress: category loading has explicit failure messages, empty-category guidance, and working Retry. Existing descriptions and image URLs populate the edit form; failed saves retain edits and release Save changes. Missing categories require selection rather than silently switching to another category. Widget tests cover recovery and preservation of existing data.
- Supplier Profile progress: explicit offline/session-expired/access-denied/service messages and Retry are implemented. Sign out remains available on load failure, handles failure without navigating, and disables duplicate attempts. The profile displays approved supplier access only for an active supplier with an organization assignment. Widget tests cover Retry, role changes, and sign-out recovery.
- Admin Order Oversight progress: explicit offline/session-expired/access-denied/service messages and Retry are implemented. Failed updates keep the last confirmed status and release controls; refresh is blocked during updates. Seven management destinations are grouped into an Administrator tools menu for phone layouts. Widget tests cover recovery, update failures, and narrow-phone navigation.
- Admin Catalog Review progress: explicit offline/session-expired/access-denied/service messages and Retry are implemented. Review confirmation and submission block other decisions and refresh. Failed decisions retain the product and release controls; products leave the queue only after server-confirmed success. Widget tests cover failure recovery, confirmation cancellation, and overlapping-action prevention.
- Admin Account Access progress: explicit offline/session-expired/access-denied/service messages and Retry preserve search and status selection. Failed saves preserve editor fields and release controls; editing blocks refresh and overlapping updates, with cancellation blocked during submission. Server-confirmed status changes remove accounts from mismatched filters. Widget tests cover retry, failed saves, exclusive submission, self-change protection, cancellation, and status-filter consistency. Live authorized account updates remain unverified.
- Admin Supplier Approvals progress: explicit offline/session-expired/access-denied/service messages and Retry preserve the status filter; registration stays disabled until loading succeeds. Failed registration/status requests retain draft fields or audit reasons and release controls without reporting success. One form/action is active at a time; pending requests block cancellation, back navigation, refresh, and overlapping actions. Controllers remain alive through form closing animations. Widget tests cover recovery, confirmed filter updates, validation, cancellation, and pending-request guards. Live authorized supplier registration/approval remains unverified; this does not implement Clerk invitations.
- Admin Audit Log progress: explicit offline/session-expired/access-denied/service messages and Retry preserve query/source selection. Overlapping loads are blocked; late responses after leaving the screen are ignored. Search input matches the server length limit, including multi-unit characters; record details tolerate missing fields and empty action labels. Widget tests cover recovery, empty results, details, search bounds, pending requests, and screen disposal. Read-only access remains administrator-protected on the server; live authorized audit reads remain unverified.
- Admin Payment Reconciliation progress: explicit offline/session-expired/access-denied/service messages and Retry preserve the status filter. Failed updates retain settlement references, selected status, and audit reasons while releasing controls. Editing blocks refresh and overlapping actions; pending submissions block cancellation/back navigation. Only server-confirmed saves update the ledger and remove records from mismatched filters. Controllers are disposed with the dialog, and payment cards/editor fit a tested 320-pixel phone layout. Widget tests cover recovery, rejection, validation, cancellation, pending saves, disposal, filter consistency, and narrow layout. Live authorized ledger updates remain unverified; this records pay-at-pickup status and does not process payments/refunds.
- [x] Admin Product/Category recovery slice: explicit load-failure messages and Retry preserve search/status filters. Pause/resume and history actions are exclusive, failed product mutations retain the last confirmed state, and category loading has Retry/empty handling. Category create/visibility dialogs retain failed drafts/reasons, block dismissal during submission, and own controllers through closing animations. Server-confirmed changes maintain filter/visibility consistency. Focused widget tests and 320-pixel phone layouts passed; live authorized writes remain unverified.
- [x] Admin Order Management recovery slice: explicit load-failure messages and Retry preserve filters. Override dialogs retain failed reasons, require validation, and block dismissal/overlapping actions during submission. Confirmed responses update the list and status filter; history failures release controls and can be retried. Focused widget tests and a 320-pixel phone layout passed; live authorized fulfillment remains unverified.
- Final verification pass (2026-10-06): server tests passed 20 with 2 live integration tests skipped; TypeScript typecheck/build and Flutter analysis passed. Staging `/api/v1/health` and `/api/v1/health/ready` returned 200; unauthenticated `/api/v1/me` returned 401. Disposable `CAMPUSKART_TEST_DATABASE_URL` and fresh `CAMPUSKART_TEST_STAFF_TOKEN`, `CAMPUSKART_TEST_SUPPLIER_TOKEN`, and `CAMPUSKART_TEST_ADMIN_TOKEN` are missing from the current environment/local configuration. No Android device is connected. Do not mark live role access, concurrency, migration application, or Android end-to-end acceptance complete from these checks.
- Final Flutter verification (2026-10-06): all 180 tests passed and analysis was clean. The existing Payment Reconciliation expired-session test was aligned with its current Sign in action; that screen implementation was preserved.
- Android demo build verification (2026-10-06): configured `flutter build apk --debug` passed; `build/app/outputs/flutter-apk/app-debug.apk` exists and the staging API URL was independently found in its debug kernel. This artifact is debug-signed, not a production release. No Android device/runtime acceptance was performed.
- Test account provisioning (2026-10-06): the three project-owner-supplied Clerk IDs are verified as active staff, administrator, and supplier records in the configured Neon database. The existing staff record was preserved; administrator/supplier records and an active `campuskart-test-supplier` organization were created with audit records in one transaction. `server/scripts/provision-test-accounts.mjs` supports read-only checks and non-overwriting provisioning without storing identities/credentials in source. This verifies database role setup, not Clerk sign-in or live API role acceptance; fresh session tokens and Android verification remain pending.
- Administrator sign-out progress: Order Oversight has an always-visible Sign out action during loading, empty, and failure states. Clerk sign-out must succeed before returning to Get started and clearing the full navigation stack. Failed attempts preserve the screen and allow retry; duplicate attempts and administrator actions are disabled while signing out. Sign out is blocked during a fulfillment mutation. Expired-session return to sign-in uses the same guarded cleanup. Widget tests cover navigation reset, failure/retry, duplicate guards, and sign-out during loading; real-device Clerk sign-out remains unverified.
- [ ] Define shared typography, spacing, color, form validation, localization, and accessible screen-reader labels.
- [ ] Replace emoji imagery with approved product images and document image sizing/attribution rules.

## Phase 3 — Identity, roles, and campus access

- [x] Add server-side Clerk session verification and a protected identity endpoint; live verification awaits Clerk instance configuration.
- [x] Connect the Flutter sign-in flow to the API using refreshed Clerk session tokens; keep Clerk server packages and secrets in `server/`. Live verification still requires configured credentials.
- [ ] Enforce authorization on backend APIs for staff, supplier, and administrator roles; never rely on client-side role checks alone.
- Authorization hardening progress: centralized role middleware protects staff cart and order-placement routes; order capability and resource-ownership policy tests cover staff, supplier, and administrator boundaries. Live database integration coverage remains before marking this complete.
- [ ] Apply the agreed campus access policy server-side and define secure exceptions for approved remote work, if any.
- [ ] Protect tokens and sensitive local state with platform-secure storage; clear session data on logout/deactivation.
- [ ] Production follow-up outside the college demo: add rate limiting. Privileged audit events and denied/expired access handling should be checked separately for the demo.
- [ ] Acceptance: an unapproved account and a caller lacking the needed role cannot read or mutate protected data through direct API requests.

## Phase 4 — Catalog and supplier operations

- [x] Add protected catalog read endpoints and connect the staff Home product list to backend product, category, supplier, price, unit, image, and availability data. Live authorized reads still require an approved account with published products.
- [x] Implement server-backed search, category filtering, client sorting, and pagination in the staff discovery screen.
- [x] Implement the protected server-backed product detail endpoint and connect the Flutter detail screen. Cart persistence remains separate.
- [x] Implement supplier product creation/editing, price changes, stock updates, availability, and catalog review states. Supplier changes are ownership-scoped and return to `pending_review`; administrators can review, publish, reject, pause, and resume listings. Live authorized reads still require configured Clerk/Neon values.
- [x] Validate price/stock changes and retain an administrator-visible change history. Product create/edit/review mutations append actor, action, changed fields, and timestamp records; live database migration/read verification remains.
- [ ] Acceptance: staff see current sellable items and prices; a supplier can only manage products they are authorized to manage.

## Phase 5 — Cart, orders, and fulfillment

- [x] Persist cart per signed-in staff account with server-side quantity and availability validation on cart updates.
- [x] Revalidate cart prices and availability in the order-submission transaction; reject changed stock or an empty basket without silently changing the total.
- [x] Implement order placement with an idempotent server transaction and clear confirmation/reference. Checkout now uses a database function that locks account, cart, and product rows before changing stock; its migration and disposable-database concurrency test still require execution against an isolated Neon database.
- [x] Define the order state model and enforce placement plus staff cancellation transitions with an append-only status event.
- [x] Implement supplier/admin fulfillment transitions from accepted through completed, with assignment and role checks in the Hono API. Supplier accounts can advance only their fully assigned orders; administrator accounts can transition any order.
- [x] Add the first live staff order tracking, order history, server-backed order detail, and validated reorder slice.
- [x] Add the first supplier fulfillment queue/detail and administrator order-oversight UI, routed only after server-owned role validation. Get Started now exposes explicit Supplier and Administrator sign-in entries; both reuse Clerk authentication and the server-owned `/me` role gate, while the selected entry cannot grant or impersonate a role. Supplier invitation/onboarding and live authorized sign-in verification remain pending.
- [x] Add the first supplier profile/support UI with server-owned identity/status display and sign out. Organization access remains administrator-managed.
- [x] Add the first administrator catalog review queue with server-protected pending-product reads and confirmed approve/reject actions.
- [x] Add administrator account access management with protected account reads, status filtering, role/status/supplier updates, mandatory audit reasons, and self-change protection. Clerk invitations and session revocation remain separate integrations.
- [x] Add administrator supplier approval management with protected organization registration/listing, contact verification fields, audited approval/suspension, and supplier-account suspension on organization suspension. Re-approval does not automatically restore individual account access.
- [x] Add administrator product/category management with protected full-catalog reads, status filtering, product pause/resume, catalog history viewing, and audited category creation/visibility controls.
- [x] Add administrator order management with server-side status/supplier/date/cancellation filters, transition history, and required recorded reasons for administrator fulfillment overrides.
- [x] Notify staff about meaningful order status changes through the in-app order inbox. Android push delivery remains pending college-approved Firebase configuration.
- [ ] Acceptance: stock cannot be oversold by concurrent orders and failed submissions do not create duplicate orders.

## Phase 6 — Payments and reconciliation

- [x] Confirm the project-owner demo choice: pay at pickup plus Razorpay test payments. Formal approval for real payments remains a production follow-up.
- [x] Implement Razorpay test integration through the backend without storing raw card data. Configuration and live Android/provider acceptance remain open in the college completion pass below.
- [x] Track payment separately from fulfillment. Online checkout signatures and captured/full-refund provider callbacks are verified by the server; online records cannot use manual pay-at-pickup reconciliation.
- [x] Provide administrator pay-at-pickup reconciliation/refund records with settlement references and audit records. College payment-method approval remains required before production.
- [ ] Acceptance: order/payment states remain consistent through retries, delayed callbacks, cancellations, and refunds.

## Phase 7 — Administration and operations

- [x] Build protected admin management for users, supplier approvals, categories/products, orders, and payment records. Administrator-only account access, supplier organization approval/suspension, catalog review, product/category management, order management, and pay-at-pickup reconciliation are implemented in code with audit records. Live database migration verification remains required.
- [x] Add searchable audit records for access grants, catalog edits, stock changes, order actions, and payment actions. The administrator-only unified read API and audit-log screen are implemented; live database migration/read verification remains required.
- [x] Add the code-side operational baseline: cache-safe liveness/readiness responses, Worker observability configuration, and an operations runbook covering monitoring, backup/restore, support ownership, incident response, and release guardrails. College-owned monitoring, backup storage, named contacts, alert routing, and restore exercises remain unconfigured and require approval.
- [x] Add deploy-safe endpoint/secret configuration scaffolding: separate Worker environment markers, ignored local Worker-secret template, staging/production dry-run scripts, and a production release configuration contract. Actual production endpoint values, Wrangler secrets, deployment, and live validation remain blocked on the named college deployment owner and approvals.

## Phase 8 — Verification and release

- Staging deployment verified on 2026-10-06: latest server code deployed to `campuskart-api-staging` (version `a34823f6-dcac-4e3d-b1b0-8fb84efa1a19`). Server tests passed 20 with 2 live integration tests skipped; typecheck and Wrangler staging dry run passed. Live `/api/v1/health` and `/api/v1/health/ready` returned 200; unauthenticated `/api/v1/me`, `/api/v1/admin/accounts`, and `/api/v1/supplier/products` returned 401. Existing Clerk/Neon Worker secrets were retained; production was not changed. Authenticated role/device verification remains pending.

- [x] Add unit tests for validation, cart totals, inventory bounds, order state/idempotency rules, and role policy. These are pure code-level tests; Neon transaction, concurrent-stock, and direct protected-route integration coverage remain separate work.
- [x] Add widget tests for core entry screens and accessibility semantics. Launch, workspace selection, staff sign-in controls, restricted-network messaging, and key labels are covered; full role-workspace screen coverage remains a later device/integration test concern.
- [ ] Add backend/API integration tests, including direct unauthorized requests and concurrent stock updates.
- API verification progress: live staging liveness/readiness passed on 2026-10-05; unauthenticated `/api/v1/me` returned `401`. Local protected-route smoke tests pass. Disposable-database concurrency and real Clerk role tests are implemented but remain unverified until an isolated database and fresh approved test tokens are provided.
- [ ] Verify on supported Android OS versions and representative phone/tablet sizes, including poor network and app restart cases.
- [ ] Complete privacy/security review, dependency review, release signing, versioning, and college distribution approval.
- [x] Publish staff/supplier/admin help and handover material in `COLLEGE_DEMO_HANDOVER.md`, external integration instructions in `INTEGRATIONS_SETUP.md`, and owner/rollback boundaries in `OPERATIONS_RUNBOOK.md`. Production owners are explicitly still unassigned.

## College completion pass (2026-10-06)

- [x] Correct Clerk startup loading: the SDK loading tree is a dedicated splash MaterialApp without ClerkAuthBuilder. Slow SDK initialization can no longer expose auth-dependent content through the 1.5-second normal splash timer. Missing-provider previews/session restore offer recovery rather than an assertion.
- [x] Implement server-owned Razorpay test checkout, signature plus captured-status verification, webhook processing, stored-provider-order reuse, lost-callback synchronization, full-refund verification and monotonic refund state. A serialized database payment claim prevents simultaneous fulfillment/payment-method selection. Provider events are append-only and duplicate deliveries are idempotent.
- [x] Add staff Order payment screen, entry points from confirmation/details and provider-managed indicators in the administrator ledger. Preserve pay-at-pickup and reject manual edits of online records. Checkout no longer displays an invented pickup time/location or claims a college-ID payment method.
- [x] Implement optional staff Android FCM permission/registration, token rotation, logout cleanup, generic foreground/background messages and Worker-compatible OAuth/FCM sending after committed status changes. Preserve the durable in-app inbox when optional push fails. Firebase setup remains separate.
- [x] Apply the complete schema atomically on configured Neon. Live inventory found missing `payment_records` and `support_requests`, which were added without replacing existing data. Integration checks confirm device/event tables, provider columns and payment-claim function. This is schema verification, not live shopping/payment acceptance.
- [ ] Configure Razorpay test API/webhook secrets in local environment and staging Worker, configure automatic capture and signed webhooks, then verify test checkout/cancel/restart/capture/full refund on Android. Credentials are currently absent. Partial refunds and in-app refund initiation are not implemented; full refunds use the provider dashboard.
- [x] Configure the owner's Firebase project, Android `google-services.json` and staging Worker service-account secret.
- [ ] Verify permission, delivery, token rotation, notification taps and logout on a Google Play services Android device. Push is staff-only.
- [ ] Perform authenticated staff/supplier/admin Android and direct-API acceptance with fresh sessions, plus isolated Neon concurrency tests. No Android device or disposable integration database is currently available.

Verification for this pass: 212 Flutter tests passed; full-workspace Flutter analysis is clean and all 127 app/test Dart files pass the formatting check; 43 server tests passed with two credential/disposable-database integration checks skipped; API typecheck/build and staging Worker dry-run passed. The configured Android debug APK was rebuilt with the staging API/public Clerk configuration and its Android Debug signature was independently verified. Staging Worker version `287f0ba3-34d0-46b5-aa03-de9ac5609a57` includes the new integrations and provider audit source; production was not changed. Health/readiness returned 200 and unsigned protected requests returned 401; the unconfigured payment webhook returns 503 as expected. A nullable-email error in the ignored local `test_clerk.dart` diagnostic was corrected without deleting it; a pre-existing account-screen formatting discrepancy was also normalized without a design change. External payment/Firebase configuration and actual Android signup/shopping/payment/push remain unverified.

## Current honest completion state

Registration verification: 198 Flutter tests passed; Flutter analysis is clean; 30 server tests passed (two live integration tests skipped); TypeScript and staging Worker dry-run passed. A configured staging Android debug APK was rebuilt. Both registration SQL statements passed read-only Neon EXPLAIN checks; this is SQL/schema validation, not an authenticated registration transaction or approval/device proof.

Registration update (2026-10-06): staff/supplier in-app signup supersedes the older invitation-only onboarding notes below. Verified applicants remain pending until administrator approval. The additive contact-email migration was applied and checked on configured Neon; the backend was deployed to Cloudflare staging. Health/readiness returned 200 and unauthenticated registration GET/POST returned 401. The configured Clerk instance reports public signup, required email-code verification, and successful native environment requests. These checks do not prove email delivery or Android signup/approval end-to-end; those live checks remain open.

Catalog seed update (2026-10-06): the configured Neon database now contains the original `Cafe` category plus starter categories `Vegetables`, `Fruits`, `Groceries`, `Beverages`, `Stationery`, and `Office Supplies`. Missing categories were inserted idempotently with active visibility and six audit events; the original category was preserved. Products still need to be added by approved suppliers.

Catalog icon update (2026-10-06): staff Home category cards and administrator category management now use meaningful Material icons for the six starter categories, with an accessible label and a neutral fallback for future server-created category names. No image dependency was added.

The college-demo code includes in-app verified staff/supplier signup with pending administrator approval, server-owned role routing, discovery/catalog/cart/order/history/tracking/reorder/support, supplier product/fulfillment workflows, administrator management/reconciliation/audit, category icons and the in-app order inbox. Optional Razorpay test payment and staff FCM integration code is implemented; external keys/Firebase setup and live provider/device tests remain pending. The complete schema including previously missing payment/support tables has been applied atomically to configured Neon. Historical verification counts above describe earlier passes; use the college completion pass for current status. Live authenticated Android acceptance, isolated concurrency tests, production signing and college-owned operational approvals remain unverified. No campus gateway allowlist or production infrastructure certification is implied.

