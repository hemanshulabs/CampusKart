# CampusKart screen design blueprint

This file is the single screen inventory and design reference for the Flutter Android app. The initial design pass covered launch and pre-authentication screens; later sections track the server-backed shopping and role-specific screens added since then.

The copy-ready brief for designing the pending screens is in [`SCREEN_DESIGNER_PROMPT.md`](SCREEN_DESIGNER_PROMPT.md).

## Implementation status

- **Staff/supplier registration and access request:** `lib/features/auth/registration_screen.dart` creates Clerk identities, verifies email codes, submits server-owned pending requests, displays pending/suspended/deactivated states, checks approval, and signs out. Registration is available from Get started, shared sign-in (not the admin entry), and Supplier workspace. The session gate restores unapproved applicants into this flow rather than discarding their sessions. Administrator Account access displays verified contact emails; Supplier approvals activates organizations before Account access activates supplier contacts. Public applicants cannot register administrator accounts or grant themselves access. Live Android signup/email and approval round-trip remain unverified.

- **Splash:** Implemented as a brief branded transition into the Get started entry screen.
- **Get started:** Shared sign-in, supplier access, and staff/supplier registration entries are implemented. Applicants request a role; only the server-approved role determines workspace access.
- **1. Sign in:** Implemented as a shared Clerk sign-in screen with Staff, Supplier, and Administrator entry labels. The labels only provide context; the server-owned account gate routes active accounts to the returned role workspace and rejects unapproved or mismatched accounts.
- **Session expired:** Implemented at the authenticated workspace gate for server `401` responses, explaining why sign-in is required again and providing an accessible return action. Feature-level offline and session-expired handling remains pending.
- **Access information:** Explains in-app registration, email verification, administrator approval, and the planned campus-network requirement. It does not determine authorization.
- **Staff discovery/catalog:** Implemented as a protected catalog browser with search, category filters, client sorting, pagination, loading/empty/error/retry states, and explicit offline/service/session-expired messages. Its server-backed Product Details screen provides the same flow-specific failure states and Retry action. Shopping Cart and Checkout now provide the same protected loading and failure handling before account-scoped cart actions and order placement. Add-to-basket, account-scoped cart persistence, live checkout, server order confirmation, order history, status tracking, order details, and reorder are implemented.
- **Home, category listing, and search results:** Home's category strip now comes from the protected catalog, and its search/category controls open the shared discovery browser with an initial query/category. Sample products, fabricated result counts, and inactive delivery/offers preview sections are removed. Live authorized device verification remains pending.
- **Staff orders:** Live history, tracking, refresh, cancellation, server-backed order details, and validated reorder are implemented. Order History, Order Details, and Order Tracking distinguish offline failures, service failures, and expired sessions with separate Retry actions. Tracking checks the current order status before offering cancellation.
- **Help and order support:** Staff can select an owned order, submit an issue with a message, receive a saved reference, and see their request status. Load failures have explicit offline/service/session-expired messages with Retry. Failed submissions keep the message for retry; submission is disabled during order refresh. Administrators open Support requests, review the complaint and mark it resolved with a staff-visible reply. Staff refresh to see the reply. Published support hours remain pending.
- **Supplier/admin fulfillment:** Role-routed supplier order actions, supplier product list, add-product submission, edit-product flow, and administrator order oversight are implemented in code. The supplier order queue and order details have explicit offline/session-expired/access-denied/service messages with Retry; failed status updates retain the last confirmed order status and release the update controls. Order Details blocks refresh during an update. Get Started has explicit Supplier and Administrator sign-in entries, both using the shared Clerk/server gate. Supplier invitations/onboarding and live authorized sign-in verification remain pending.
- **Supplier product list:** Explicit offline/session-expired/access-denied/service messages with Retry. Search and status filters survive retry; unmatched searches and an empty catalog have distinct messages. Add product becomes available after a successful catalog load.
- **Supplier Add Product:** Category loading has explicit failure messages with Retry and an empty-category state. Retry preserves typed fields and clears old errors; failed creation retains the draft and asks the supplier to check the catalog before resubmitting an unconfirmed request.
- **Supplier Edit Product:** Category Retry clears old errors; empty categories have recovery guidance. Existing description/image values populate the form, missing categories require explicit selection, and failed saves retain edits and release the save control.
- **Supplier Profile:** Explicit failure messages with Retry; Sign out remains available while loading or after failure. Sign-out failures retain the screen and allow retry. Approved supplier details require a current active supplier account with an organization assignment.
- **Admin Order Oversight:** Explicit failure messages and Retry; failed status updates retain the last confirmed status. The Administrator tools menu links to audit, payments, orders, products, suppliers, accounts, and catalog review within phone toolbar space. A persistent Sign out button remains available during loading and failure; successful Clerk cleanup clears navigation and returns to Get started, failed cleanup permits retry, and duplicate sign-out/administrator actions are blocked while pending.
- **Admin Catalog Review:** Explicit failure messages and Retry; one decision can be confirmed/submitted at a time, with refresh disabled while pending. Failed decisions keep products in the queue and release controls; confirmed success removes the reviewed product.
- **Admin Account Access:** Explicit failure messages and Retry preserve search/status filters. Failed saves retain edits and permit retry; editor controls prevent overlapping changes and dismissal during submission. Confirmed status changes maintain filter consistency. Self-change protection remains server-owned as well as reflected in the UI; live account-update verification is pending.
- **Admin Supplier Approvals:** Explicit failure messages and Retry retain the status filter. Failed registration or approval requests preserve form fields/reasons and release controls; only server-confirmed changes alter the list. Pending forms block dismissal and overlapping actions. Registration requires successful list loading; Clerk invitations and live authorized verification remain separate work.
- **Admin Audit Log:** Explicit failure messages and Retry retain search/source selection. Overlapping loads are blocked, search respects API length limits, and late responses after leaving the screen are ignored. Read-only detail dialogs tolerate missing recorded fields and empty action labels. Live authorized audit reads remain unverified.
- **Admin Payment Reconciliation:** Explicit failure messages and Retry preserve status selection. Failed saves retain reference/status/reason edits; pending submissions block dismissal and overlapping actions. Server-confirmed saves maintain ledger filter consistency. Dialog-owned controllers and a narrow-phone card layout are widget-tested. Live authorized updates remain unverified; the screen records settlement/refund status, not payment processing.
- **Admin Product/Category Management:** Explicit failure messages/Retry preserve filters. Product actions and history loads are exclusive; failed writes retain the last confirmed product state. Category loading has Retry; audited create/visibility forms preserve drafts and block dismissal while pending. Narrow-phone layouts are widget-tested; live authorized writes remain unverified.
- **Admin Order Management:** Explicit failure messages/Retry preserve filters. Audited override forms retain failed reasons and block overlapping actions/dismissal while pending; only confirmed responses change status/filter results. History failures release controls and can be retried. Narrow-phone layout is widget-tested; live fulfillment remains unverified.
- **Notifications:** Implemented as a protected server-backed in-app order inbox with offline/service/session-expired messages and a separate Retry action. Failed read updates stay unread and can be retried; duplicate pending read updates are suppressed. Push delivery is outside the college demo target.
- **Staff profile:** Prefers the server-owned display name, with Clerk name/email shown only when available and a neutral fallback otherwise; access status remains server-owned. Support and sign out are available. Notification preferences and Terms & Privacy content are not yet implemented; the existing preferences entry opens the order inbox.
- **Remaining screens and production decisions:** Check the inventory below and `docs/TODO.md`; implementation of a screen does not establish live migration, authorized verification, or college approval.

The initial visual pass uses the supplied DoorDash references only for general visual quality cues: restrained surfaces, clear typography, and simple navigation. It focuses on CampusKart identity, role selection, staff sign-in, and access guidance before product screens are designed.

## Product and design direction

CampusKart should feel like a well-run campus provisions counter: quick to scan, dependable, and locally grounded. Use a warm paper background, forest-green navigation and primary actions, and small produce-inspired accents for category and order status. Keep layouts crisp and operational; avoid generic gradient banners, oversized decorative illustrations, and emoji as product photography.

Product imagery should use supplier-approved photos with a consistent crop. If a photo is unavailable, use a quiet category illustration on a neutral surface. Prices, quantity units, stock state, pickup timing, and order status must remain easy to compare at a glance. Use a humanist typeface with Devanagari coverage if Marathi is enabled; confirm the language set before selecting and bundling fonts.

### Android layout system

- Design for one-handed phone use first, with content that also adapts to larger phones and tablets.
- Use a compact top app bar with the current role/context and a consistent back action on detail flows.
- Keep primary actions at the bottom of short forms and checkout flows, clear of system navigation insets.
- Use persistent role-specific bottom navigation with no role picker: staff use **Shop, Orders, Cart, Profile**; suppliers use **Overview, Products, Orders, Profile**; administrators use **Overview, Catalog, Orders, More**. The **More** area links to users, suppliers, payment records, and audit log.
- A successful Clerk sign-in does not determine app permissions. Load the server-owned account status and role, then open only the matching area.
- Show campus access as a calm status message when useful. If the API is blocked off campus, explain how to connect to campus Wi-Fi or the approved VPN; do not imply that GPS determines access.
- Use text and icons together for status. Preserve readable contrast, screen-reader names, scalable text, visible focus, and comfortable touch areas in line with the WCAG 2.2 AA target.

## Staff screens

| # | Screen | First-pass layout and primary interaction |
|---:|---|---|
| 1 | Sign in | **Preview implemented.** College identity and private-use explanation above an unconnected sign-in action. No open sign-up or role selector. |
| 2 | Access restricted | Distinguish account-not-approved from campus-network-required. Give the next action: contact the campus administrator or connect to campus Wi-Fi/approved VPN. |
| 3 | Home and product discovery | Planned. Search, category strip, pickup cutoff, and product cards with price, unit, and stock. |
| 4 | Product search results | Search query and removable filters above a result count and scannable products. Provide a clear no-results reset. |
| 5 | Product category listing | Planned. Category title, sort/filter controls, and product cards for predictable comparison. |
| 6 | Product details | Large product image, name, supplier, unit price, stock state, quantity control, and add-to-cart action. Explain any supplier-specific availability. |
| 7 | Shopping cart | Editable quantities, current price and unit, item availability, subtotal, and a clear continue-to-checkout action. Flag prices/stock that need revalidation. |
| 8 | Checkout and pickup details | Order summary, configured campus pickup point and pickup window, pay-at-pickup note, and final price/stock revalidation. Do not show card-entry fields. |
| 9 | Order confirmation | Clear confirmation, order reference, pickup location, date and window, order total, payment options and tracking. |
| 10 | Active order tracking | One vertical status timeline from placed through accepted/preparing/ready/completed, with pickup instructions and support access. |
| 11 | Order history | Searchable chronological list with order reference, date, total, pickup point, and concise state. |
| 12 | Order details | Item/quantity/price snapshot, status timeline, pickup information, payment state, cancellation eligibility, and order-linked support. |
| 13 | Help and order support | Implemented as an order-linked request form with issue type, message, saved reference, and request status. Refresh shows the resolution. Support hours await approval. |
| 14 | Notifications | In-app order updates as the source of truth, grouped by date. Push messages remain generic and link here for details. |
| 15 | Staff profile and sign out | Account identity, current access state, notification preference, help link, and sign out. Do not offer self-service role changes. |

## Supplier screens

| # | Screen | First-pass layout and primary interaction |
|---:|---|---|
| 16 | Supplier sign in | Clerk sign-in with the same no-open-sign-up treatment; server-approved supplier membership chooses the workspace. |
| 17 | Supplier dashboard | Today’s assigned orders, items needing stock attention, catalog review status, and next pickup cutoff. |
| 18 | Supplier product list | Search and status filters for draft, pending review, published, and paused items; show current stock and price. |
| 19 | Add product | Short form for name, category, unit, price, stock, and approved image. Save as pending review; validate positive price and nonnegative stock. |
| 20 | Edit product, price, and stock | Separate stock adjustment from catalog/price edits; show pending-review state and who last changed it. |
| 21 | Supplier order queue | Implemented as a protected assigned-order list with refresh, empty/error states, status chips, pickup details, and controlled fulfillment actions. |
| 22 | Supplier order details and fulfillment update | Implemented as a protected read-only order snapshot with item quantities, pickup handoff details, and controlled accepted → preparing → ready updates. |
| 23 | Supplier profile | Implemented with server-owned supplier identity/status, read-only access guidance, approved support direction, refresh/retry states, and sign out. Supplier users cannot change organization access. |

## Administrator screens

| # | Screen | First-pass layout and primary interaction |
|---:|---|---|
| 24 | Administrator sign in | Clerk sign-in; admin status comes from server-owned role data and must never be selected by the user. |
| 25 | Administrator dashboard | Operational summary of pending supplier/catalog reviews, orders needing attention, access requests, and reconciliation work. |
| 26 | User and staff access management | Implemented as an administrator-only searchable account list with status filters, server-owned role/status/supplier changes, required audit reason, self-change protection, and loading/error/empty states. Clerk invites and session revocation remain separate production integrations. |
| 27 | Supplier approvals and management | Implemented as an administrator-only supplier organization registry with pending/active/suspended filters, verified contact capture, required audit reasons, member counts, explicit approval/suspension, and protection that suspending an organization also suspends linked supplier accounts. Re-approval does not automatically restore individual account access. |
| 28 | Catalog review queue | Implemented as an administrator-only pending-review queue with supplier, price/unit, stock details, refresh/error/empty states, and confirmed approve/reject actions. |
| 29 | Product and category management | Implemented as an administrator-only full-catalog screen with status filters, product/supplier search, pause/resume actions, change-history viewing, and a category sheet for audited category creation and staff-visibility activation. |
| 30 | Order management | Implemented as an administrator-only order control desk with server-side status, supplier ID, date, and cancellation-exception filters; transition history; and required recorded reasons for administrator status overrides. |
| 31 | Payment and reconciliation records | Implemented as an administrator-only pay-at-pickup reconciliation ledger with pending/paid/refunded/failed filters, settlement references, required audit reasons, and no card-entry or provider credential handling. |
| 32 | Audit log | Implemented as an administrator-only, append-only operational history with keyword search and access/catalog/order filters. It shows actor, action, entity, time, reason, and changed fields, redacting credential-like fields. |
| 33 | Support requests | Administrator-only queue with open requests first, complaint details, a resolution form and audited status changes. |

## Main task flows

### Staff purchase

Sign in → discover/search → product detail → cart → live checkout and pickup → server order confirmation → tracking/history. Checkout revalidates stock and price in the order transaction. A changed price or unavailable item returns to the cart for staff confirmation; it never silently substitutes or submits a different total.

### Supplier operations

Sign in → review dashboard → submit or update catalog → wait for administrator review → process assigned orders → update fulfillment. Supplier data and actions are scoped to that supplier organization on the server.

### Administrator operations

Sign in → approve accounts and suppliers → review catalog → oversee orders → reconcile pickup payments/refunds → inspect audit history. High-impact changes require a confirmation that names the item or account being changed.

## Shared states and interaction rules

- Loading, empty, error, retry, offline, session-expired, and maintenance states for every data-backed area.
- Separate **account not approved** from **campus network required**. Do not leak whether an unapproved email exists.
- If off campus without the approved VPN, block catalog, profile, and order API use. The local cart may remain, but refresh all prices and stock before checkout after reconnecting.
- Disabled/out-of-stock products remain understandable and cannot be submitted. Supplier stock is confirmed before an order is accepted.
- No substitution without explicit staff approval. Cancellation is available before supplier acceptance; afterward it requires supplier/admin review.
- Confirm sign out, cancellation, account deactivation, catalog publication, price/stock changes, order overrides, and payment/refund actions.
- Display payment-at-pickup status without capturing payment credentials. Use generic push text; show order details only after the user opens the authenticated app.

## Decisions still needed before visual approval

- College confirmation of roster owner, campus/VPN access ranges, pickup location and actual hours, supplier approval owner, support hours/contact, payment reconciliation, and retention schedule.
- Confirm whether the first release supports English only or English and Marathi before choosing bundled fonts and finalizing copy.
- Review this proposed information hierarchy and role navigation before implementing Flutter screens.
