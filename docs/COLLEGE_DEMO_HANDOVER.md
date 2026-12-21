# CampusKart college demo handover

This guide describes the implemented college-demo workflow, not a production certification. Refer to `TODO.md` for verification gaps and `INTEGRATIONS_SETUP.md` for external payment/push setup. Production owners and rollback instructions are in `OPERATIONS_RUNBOOK.md`; the college has not assigned those owners yet.

## Staff

Get started → Staff sign-in → Create account → verify the emailed code → request staff access. The request remains pending; an administrator checks college eligibility in Account access and activates the account. Email verification is not staff authorization. A pending/suspended/deactivated user cannot shop and can refresh status or sign out.

After approval: Home → category/search → product details → basket → checkout → confirmation → tracking/history/details. Prices and stock are checked on the server at placement; retries use an idempotency key. Confirmation contains the actual pickup location/window. Order details support reorder, payment status/options and order-linked support. Staff can cancel only a placed order; later cancellations require administrator review. The in-app Notifications inbox stores order updates; Android push is optional and requires Firebase. Enable the bell in Notifications. Tapping a system notification opens the inbox after staff access is confirmed. The inbox also works without push.

Pay-at-pickup remains available. Online payments use Razorpay **test mode only**, selected after placement, and are confirmed by the server. Never collect payment again at pickup for an order already selected for online payment. For uncertainty, refresh payment status instead of paying again.

## Supplier

Get started → supplier entry → Create supplier account → verify email → enter contact/display name and organization → request access. An administrator must approve **both** the organization in Supplier approvals and the user account in Account access. No manual Clerk dashboard user creation is required for ordinary signup.

After approval: Supplier dashboard → product list → add/edit product, category, unit, price, stock and HTTPS image URL → administrator catalog review → publish. Changes return to review as defined by the server. Each supplier sees only its own items and subtotal. Open the order and choose **Accept order** or **Reject order**. Rejections require a reason visible to staff and restore stock for that supplier only. Accepted orders move through **Mark Preparing**, **Mark Ready**, and **Confirm collection**. For pay at pickup, collect only the displayed supplier subtotal and choose **Paid and collected** after handoff. If payment is already recorded, do not charge again.

Staff tracking and the administrator dashboards show each supplier separately. The overall status follows the least advanced active portion. Rejected or cancelled portions do not hold up other suppliers. Staff cancellation ends when any supplier accepts. The payment record becomes paid after all remaining portions are collected. For online or already-paid orders, route rejection and refund exceptions to an administrator.

Visible supplier and administrator order dashboards and staff tracking refresh every 15 seconds. Supplier and administrator alerts are in-app only. Android push is for staff.

## Administrator

Get started → administrator sign-in → sign in with an already provisioned active administrator identity → Order Oversight dashboard. There is no public administrator registration or separate browser dashboard. The backend role decides access; choosing the administrator entry cannot grant that role.

Use Order oversight to monitor progress and exceptions. In Order management, use **Admin override** on a specific supplier only for exceptions. Enter a reason and review History to see the actor and timing. Administrator tools provide Account access, Supplier approvals, Catalog review, Product/category management, Order management, Payment reconciliation, Support and Audit log. Create categories in Product/category management → Categories → Add category; supply the name and audit reason. Suppliers then choose these categories for their products. Reuse the six starter categories rather than creating duplicates.

In Administrator tools, open Support requests and expand an open complaint. Select Resolve request, enter the outcome visible to staff, then select Mark resolved. Staff can refresh Help & Support to see it. The Support filter in Audit log shows the action without copying complaint text. Resolving a complaint does not initiate a refund.

New orders keep their original campus pickup date even on checkout retry. The demo uses weekdays and the configured campus time zone. Orders outside the configured service window or at or after cutoff move to the next working day. College holidays are not configured. Older orders show only their original window.

Review pending staff eligibility before activating accounts. Approve supplier organizations before activating their supplier users. Access, catalog, fulfillment and reconciliation changes require audit reasons where the API enforces them. Manual payment reconciliation applies only to pay-at-pickup; Razorpay records are provider-verified. Full online test refunds are initiated in the Razorpay dashboard. Sign out is available on the administrator dashboard and clears navigation after Clerk confirms logout.

## Run and verify

From the repository root, run `tool/run_flutter_dev.ps1 -ApiBaseUrl <configured-staging-api-base-ending-in-/api/v1>` after placing the public Clerk key in ignored `server/.env`. The helper passes only public app settings. Connect an Android phone with USB debugging first. `flutter build apk --debug` produces a debug-signed demo; do not describe it as a production-signed release.

From `server/`: `npm run typecheck`, `npm test`, `npm run build`, `npm run worker:check:staging`. From the root: `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze lib test --no-pub`, `flutter test --no-pub`. Apply approved schema changes with `npm run db:migrate` before deploying the matching API.

Demo acceptance still requires a real staff registration/email/approval cycle, supplier signup plus both approvals, administrator sign-in/sign-out, product creation/review/publish, staff purchase and stock changes, supplier/admin fulfillment, cancellation/restock, support resolution, account suspension, app restart, offline recovery and role-denied direct API requests. Include Razorpay test capture/full refund and Android push only after configuring their external accounts. Run the disposable-database concurrency and fresh-Clerk-token integration tests described in `AUTH_SETUP.md`. Do not run destructive test fixtures against the application database.

## Media and UI

Use the existing CampusSans font, red brand palette, Material icons and original cart artwork. Product images are supplier-provided HTTPS URLs with image-error fallbacks; no fabricated product photography is included. Use square, consistently cropped images, preferably about 800×800 pixels, with permission to use them. Avoid large downloads, personal documents and copyrighted images without a license. Category cards use recognizable Material icons; unknown categories use a neutral fallback. English is the current interface language; additional localization and a college accessibility sign-off remain future work.

## Limits and ownership

The staging service has server-side identity/role/ownership checks. A college-network/VPN gateway allowlist is not deployed; current staging reachability must not be presented as campus-network enforcement. Production signing, hosting ownership, privacy/retention approvals, backups and operational contacts remain college-owned follow-up decisions, not extra demo implementation requirements. No rate-limiting system was added. Preserve database/audit records during rollback; do not drop the payment/push schema to roll back a Worker.
