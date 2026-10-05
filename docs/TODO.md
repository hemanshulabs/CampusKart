# CampusKart implementation TODO

## Product definition

CampusKart is an internal K. K. Wagh College marketplace for authorized staff purchasing items for use within campus. Product groups: vegetables, fruits, groceries, stationery, office supplies, and beverages. Suppliers manage their own products, prices, and stock. Administrators manage users, suppliers, products, orders, and payment records. Staff can search, cart, order, track fulfillment, and review order history.

## Status key

- `[x]` exists and was checked at the stated level.
- `[ ]` not implemented or not yet verified.
- App shells, folder scaffolds, and local demo behavior do not count as implemented product features.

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

- [x] Decide the initial staff identity and account policy (working project decision): invite-only Clerk accounts; a designated CampusKart administrator verifies active staff against a college-maintained roster before inviting them; a verified college email/domain alone is not sufficient. Students, alumni, and contractors are excluded unless the college explicitly approves them. Suppliers are separately invited after supplier approval.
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
- [x] Choose the MVP payment workflow: pay at pickup using a college-approved method, with payment status/reference recorded for admin reconciliation. No in-app card collection or online payment gateway in the MVP; process eligible refunds through the same approved method.
- [ ] Obtain college IT approval for hosting, network ingress/VPN, push notification service, support owner, and payment/reconciliation method before production.
- [x] Set privacy baseline: store only the Clerk user reference, role/status, and data needed to fulfill orders; keep payment credentials out of CampusKart; limit staff access to their own order records; restrict supplier access to their own catalog and assigned orders.
- [x] Set operational baseline: encrypted daily database backups to a college-approved separate location; perform a restore exercise at least quarterly; on suspected compromise, block access, revoke Clerk sessions, rotate affected credentials, preserve audit evidence, and notify the designated college incident owner.
- [x] Set accessibility target: WCAG 2.2 AA for app flows, with Android screen-reader semantics, scalable text, visible focus, sufficient contrast, and touch targets designed for accessible use.
- [ ] Obtain the college-approved data retention schedule, privacy/legal review, backup location/owner, incident contact/escalation times, and accessibility review before production data is stored.

## Phase 2 — Application structure and design system

- [x] Draft the role-based navigation, task flows, shared states, and first-pass layouts in `docs/SCREENS.md`.
- [x] Create the initial splash, staff sign-in, and access information UI preview.
- [x] Connect shared sign-in through the server's Clerk verification flow; the app obtains a Clerk session token and checks the server-owned account before entering the approved workspace. Live sign-in still requires configured Clerk/Neon values.
- [x] Route every active server-approved role into its workspace after sign-in; users cannot select or impersonate a role in the Flutter client.
- [ ] Design and implement the remaining staff order screens; discovery, catalog, cart, checkout, confirmation, details, reorder, and tracking have server-backed slices. Help & Support now submits and lists order-linked requests through protected APIs; the new support schema still requires live migration and authorized verification. Home now loads real categories and routes search/category taps into the protected catalog; fabricated delivery/offers preview sections were removed. Live authorized device verification remains pending.
- [ ] Split the app into feature-oriented presentation, domain, and data layers as data-backed features are added. Data-backed staff, supplier, administrator, auth-gate, profile, and notification screens now access the shared API through feature-local repositories. The shared API client and several domain models still live under `lib/core`; review final boundaries and live behavior before closing this broad architecture item. Staff Profile prefers the server-owned display name, keeps access status server-owned, and has a tested neutral fallback when Clerk display details are unavailable.
- [x] Define typed models for users/roles, suppliers, categories, products, inventory, carts, orders, order lines, payments, and status events. Models are kept under `lib/core` and remain separate from presentation widgets.
- [ ] Add loading, empty, error, retry, offline, and session-expired states to each flow. The authenticated session gate, staff Home/discovery catalog, Product Details, Shopping Cart, Checkout, and Order History now distinguish offline failures, service failures, and expired sessions with separate Retry actions. Equivalent flow-specific handling remains to be completed across the other feature screens.
- [ ] Define shared typography, spacing, color, form validation, localization, and accessible screen-reader labels.
- [ ] Replace emoji imagery with approved product images and document image sizing/attribution rules.

## Phase 3 — Identity, roles, and campus access

- [x] Add server-side Clerk session verification and a protected identity endpoint; live verification awaits Clerk instance configuration.
- [x] Connect the Flutter sign-in flow to the API using refreshed Clerk session tokens; keep Clerk server packages and secrets in `server/`. Live verification still requires configured credentials.
- [ ] Enforce authorization on backend APIs for staff, supplier, and administrator roles; never rely on client-side role checks alone.
- Authorization hardening progress: centralized role middleware protects staff cart and order-placement routes; order capability and resource-ownership policy tests cover staff, supplier, and administrator boundaries. Live database integration coverage remains before marking this complete.
- [ ] Apply the agreed campus access policy server-side and define secure exceptions for approved remote work, if any.
- [ ] Protect tokens and sensitive local state with platform-secure storage; clear session data on logout/deactivation.
- [ ] Add rate limiting, audit events for privileged changes, and safe handling for denied/expired access.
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

- [ ] Confirm whether payment is online, account/budget-based, or handled at pickup; obtain college approval before integration.
- [ ] If online payment is approved, integrate a compliant provider through the backend and never store raw card data in CampusKart.
- [x] Track the working pay-at-pickup state separately from order fulfillment. Online-provider callbacks remain unimplemented and require college approval.
- [x] Provide administrator pay-at-pickup reconciliation/refund records with settlement references and audit records. College payment-method approval remains required before production.
- [ ] Acceptance: order/payment states remain consistent through retries, delayed callbacks, cancellations, and refunds.

## Phase 7 — Administration and operations

- [x] Build protected admin management for users, supplier approvals, categories/products, orders, and payment records. Administrator-only account access, supplier organization approval/suspension, catalog review, product/category management, order management, and pay-at-pickup reconciliation are implemented in code with audit records. Live database migration verification remains required.
- [x] Add searchable audit records for access grants, catalog edits, stock changes, order actions, and payment actions. The administrator-only unified read API and audit-log screen are implemented; live database migration/read verification remains required.
- [x] Add the code-side operational baseline: cache-safe liveness/readiness responses, Worker observability configuration, and an operations runbook covering monitoring, backup/restore, support ownership, incident response, and release guardrails. College-owned monitoring, backup storage, named contacts, alert routing, and restore exercises remain unconfigured and require approval.
- [x] Add deploy-safe endpoint/secret configuration scaffolding: separate Worker environment markers, ignored local Worker-secret template, staging/production dry-run scripts, and a production release configuration contract. Actual production endpoint values, Wrangler secrets, deployment, and live validation remain blocked on the named college deployment owner and approvals.

## Phase 8 — Verification and release

- [x] Add unit tests for validation, cart totals, inventory bounds, order state/idempotency rules, and role policy. These are pure code-level tests; Neon transaction, concurrent-stock, and direct protected-route integration coverage remain separate work.
- [x] Add widget tests for core entry screens and accessibility semantics. Launch, workspace selection, staff sign-in controls, restricted-network messaging, and key labels are covered; full role-workspace screen coverage remains a later device/integration test concern.
- [ ] Add backend/API integration tests, including direct unauthorized requests and concurrent stock updates.
- API verification progress: live staging liveness/readiness passed on 2026-10-05; unauthenticated `/api/v1/me` returned `401`. Local protected-route smoke tests pass. Disposable-database concurrency and real Clerk role tests are implemented but remain unverified until an isolated database and fresh approved test tokens are provided.
- [ ] Verify on supported Android OS versions and representative phone/tablet sizes, including poor network and app restart cases.
- [ ] Complete privacy/security review, dependency review, release signing, versioning, and college distribution approval.
- [ ] Publish staff/supplier/admin help and handover material; document production owner and rollback procedure.

## Current honest completion state

The Flutter Android app now has a branded Get started entry flow, shared Clerk sign-in, server-owned role routing for staff/supplier/administrator workspaces, protected discovery/catalog/cart flows, live checkout, server-backed order confirmation, order details, reorder, and an in-app order notification inbox. Supplier catalog management, assigned-order queue, order detail, and controlled fulfillment transitions are implemented behind server-owned role validation. Administrator account access, supplier organization approval/suspension, catalog/order management, a pay-at-pickup reconciliation ledger, and a searchable unified audit log are implemented in code. The Hono API is deployed to a Cloudflare Workers staging URL with Neon readiness checks; production ownership, custom domain, approved endpoint values, secrets, authorized live reads, and database migration application—including the order placement function, supplier organization, and payment-record schemas—still require verification. Supplier onboarding remains invitation-only until connected to Clerk. Online payment integration, live concurrency integration verification, push delivery, and release signing remain unimplemented. Working Phase 1 policies are specified for identity/roles, campus network access, pickup and order handling, suppliers/audit, hosting/notifications/payments, and privacy/operations/accessibility. The college has not formally approved these defaults; actual campus network ranges, pickup location/hours, hosting ownership, payment/support contacts, and retention requirements remain to be confirmed before production.

