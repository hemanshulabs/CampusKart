# CampusKart college demo handover

**College demo | Android 1.0.0 (1) | 21 December 2026**

Use the Android debug build against staging with Clerk development accounts, Neon, Firebase and Razorpay Test Mode. The APK requires internet access. The presentation in the demo package opens offline. Keep the APK inside the demo group because it contains four demo email mappings. Passwords and one-time codes must stay outside the package.

## Before presenting

1. Extract the demo ZIP and open `START-HERE.html`. Keep it available in case the network is slow.
2. Use the installed app on the Motorola Edge 70 Fusion, or install the packaged APK on an Android 7.0+ demo device with `adb install -r CampusKart-1.0.0-staging-debug.apk`. If the signature differs, check the installed build before removing anything. Verify the APK with `Get-FileHash .\CampusKart-1.0.0-staging-debug.apk -Algorithm SHA256` against the manifest.
3. Prepare approved test accounts privately before screen sharing. The debug shortcuts are `staff`, `supplier`, `supplier2` and `admin`. A new device may require an emailed code. Use separate devices for simultaneous roles or sign out before switching. The server verifies the approved role.
4. For a read-only walkthrough, browse Fruits, inspect Red Apples, show the basket and stop at checkout. Use Orders to open the completed INR 85 example, CK-3DB0D399. Show how the INR 60 and INR 25 portions moved separately. Open Notifications to show supplier updates. Use the paid INR 2,500 Test Mode record CK-6FCAD86F to explain payment confirmation. Do not pay again.
5. For a new practice run, use only designated demo records. One folder and three pens reproduce the two-supplier example at the current demo prices. Placing an order reserves stock, clears the basket and creates persistent records. Confirm the order reference before changing any fulfillment status. Simulate collection only on this practice order.

## Staff

Register as staff or supplier > Staff → verify the emailed code → request staff access. The request remains pending; an administrator checks college eligibility in Account access and activates the account. Email verification is not staff authorization. A pending/suspended/deactivated user cannot shop and can refresh status or sign out.

After approval: Home → category/search → product details → basket → checkout → confirmation → tracking/history/details. Prices and stock are checked on the server at placement; retries use an idempotency key. Confirmation contains the actual pickup location/window. Order details support reorder, payment status/options and order-linked support. Staff can cancel only a placed order; later cancellations require administrator review. The in-app Notifications inbox stores order updates; Android push is optional and requires Firebase. Enable the bell in Notifications. Tapping a system notification opens the inbox after staff access is confirmed. The inbox also works without push.

Pay-at-pickup remains available. Online payments use Razorpay **test mode only**, selected after placement, and are confirmed by the server. Never collect payment again at pickup for an order already selected for online payment. For uncertainty, refresh payment status instead of paying again.

## Supplier

Register as staff or supplier > Supplier → verify email → enter contact/display name and organization → request access. An administrator must approve **both** the organization in Supplier approvals and the user account in Account access. No manual Clerk dashboard user creation is required for ordinary signup.

After approval: Supplier dashboard → product list → add/edit product, category, unit, price, stock and a gallery or camera image → administrator catalog review → publish. Changes return to review as defined by the server. Each supplier sees only its own items and subtotal. Open the order and choose **Accept order** or **Reject order**. Rejections require a reason visible to staff and restore stock for that supplier only. Accepted orders move through **Mark Preparing**, **Mark Ready**, and **Confirm collection**. For pay at pickup, collect only the displayed supplier subtotal and choose **Paid and collected** after handoff. If payment is already recorded, do not charge again.

Staff tracking and the administrator dashboards show each supplier separately. The overall status follows the least advanced active portion. Rejected or cancelled portions do not hold up other suppliers. Staff cancellation ends when any supplier accepts. The payment record becomes paid after all remaining portions are collected. For online or already-paid orders, route rejection and refund exceptions to an administrator.

Visible supplier and administrator order dashboards and staff tracking refresh every 15 seconds. Supplier and administrator alerts are in-app only. Android push is for staff.

## Administrator

Administrator → sign in with an already provisioned active administrator identity → Order Oversight dashboard. There is no public administrator registration or separate browser dashboard. The backend role decides access; choosing the administrator entry cannot grant that role.

Use Order oversight to monitor progress and exceptions. In Order management, use **Admin override** on a specific supplier only for exceptions. Enter a reason and review History to see the actor and timing. Administrator tools provide Account access, Supplier approvals, Catalog review, Product/category management, Order management, Payment reconciliation, Support and Audit log. Create categories in Product/category management → Categories → Add category; supply the name and audit reason. Suppliers then choose these categories for their products. Reuse the six starter categories rather than creating duplicates.

In Administrator tools, open Support requests and expand an open complaint. Select Resolve request, enter the outcome visible to staff, then select Mark resolved. Staff can refresh Help & Support to see it. The Support filter in Audit log shows the action without copying complaint text. Resolving a complaint does not initiate a refund.

New orders keep their original campus pickup date even on checkout retry. The demo uses weekdays and the configured campus time zone. Orders outside the configured service window or at or after cutoff move to the next working day. College holidays are not configured. Older orders show only their original window.

Review pending staff eligibility before activating accounts. Approve supplier organizations before activating their supplier users. Access, catalog, fulfillment and reconciliation changes require audit reasons where the API enforces them. Manual payment reconciliation applies only to pay-at-pickup; Razorpay records are provider-verified. Full online test refunds are initiated in the Razorpay dashboard. Sign out is available on the administrator dashboard and clears navigation after Clerk confirms logout.

## Run and verify

From the repository root, run `tool/run_flutter_dev.ps1 -ApiBaseUrl <configured-staging-api-base-ending-in-/api/v1>` after placing the public Clerk key in ignored `server/.env`. The helper passes only public app settings. Connect an Android phone with USB debugging first. `flutter build apk --debug` produces a debug-signed demo; do not describe it as a production-signed release.

From `server/`: `npm run typecheck`, `npm test`, `npm run build`, `npm run worker:check:staging`. From the root: `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze lib test --no-pub`, `flutter test --no-pub`. Apply approved schema changes with `npm run db:migrate` before deploying the matching API.

The Phase 7 verification pass passed **256/256** Flutter tests, **60/60** server tests (two disposable-database tests skipped), `dart format` (141 files, 0 changes), `flutter analyze` (0 issues), server `typecheck`, both Wrangler dry runs, and live staging probes (`/health` `200`, `/health/ready` `200 neon`, `/me` `401`, unsigned webhook `400`). Authenticated staging reads covered staff, administrator and both supplier accounts. Android checks covered staff shopping, order tracking, payment status and notification delivery. Supplier transitions and catalog approval were exercised through authenticated APIs. The INR 85 pickup was simulated. The INR 2,500 Razorpay payment was captured in Test Mode.

The packaged demo APK (`CampusKart-1.0.0-staging-debug.apk`, `192,978,779` bytes, SHA-256 `94EBB0519A97A9CB8BB47F73CFDC338E0A7B82A32B29E82D6C8552B312EB850C`) is signed with `CN=Android Debug` (cert SHA-256 `e1427bceb96ce2d98da43d99ecf51bdb2c461cc21cd25646f157b691e084d1e1`) and was scanned clean for server secrets. Do not use the stale `2026-10-05` `app-release.apk` for this demo.

Remaining checks include the supplier and admin Android walkthroughs, new-account approvals, camera/gallery selection, cancellation and full refund delivery, support and account lifecycle testing, offline and accessibility checks on physical devices, and the two isolated database suites. See the project tracker for updates. Never run destructive fixtures against staging.

## Media and UI

Use the existing CampusSans font, red brand palette, Material icons and original cart artwork. The 16 staging listings use AI-generated product illustrations uploaded through the supplier API. Prices and quantities are demo data. Replace them with verified supplier information before any real use. Use square, consistently cropped images, preferably about 800×800 pixels, with permission to use them. Avoid large downloads, personal documents and copyrighted images without a license. Category cards use recognizable Material icons; unknown categories use a neutral fallback. English is the current interface language; additional localization and a college accessibility sign-off remain future work.

## Limits and ownership

The staging service has server-side identity/role/ownership checks. A college-network/VPN gateway allowlist is not deployed; current staging reachability must not be presented as campus-network enforcement. Production signing, hosting ownership, privacy/retention approvals, backups and operational contacts remain college-owned follow-up decisions, not extra demo implementation requirements. No rate-limiting system was added. Preserve database/audit records during rollback; do not drop the payment/push schema to roll back a Worker.
