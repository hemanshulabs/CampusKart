# CampusKart screen design blueprint

This file is the single screen inventory and design reference for the Flutter Android app. The initial design pass covered launch and pre-authentication screens; later sections track the server-backed shopping and role-specific screens added since then.

The copy-ready brief for designing the pending screens is in [`SCREEN_DESIGNER_PROMPT.md`](SCREEN_DESIGNER_PROMPT.md).

## Implementation status

- **Splash:** Implemented as a brief branded transition into the Get started entry screen.
- **Get started:** Implemented with a shared sign-in entry for approved accounts and an informational supplier-access path. The server-owned role determines the workspace; users do not select their role.
- **1. Sign in:** Implemented as a shared Clerk sign-in screen with Staff, Supplier, and Administrator entry labels. The labels only provide context; the server-owned account gate routes active accounts to the returned role workspace and rejects unapproved or mismatched accounts.
- **Session expired:** Implemented at the authenticated workspace gate for server `401` responses, explaining why sign-in is required again and providing an accessible return action. Feature-level offline and session-expired handling remains pending.
- **Access information:** Implemented as a help screen describing invitation-only access and the planned campus-network requirement. It does not determine a user's authorization.
- **Staff discovery/catalog:** Implemented as a protected catalog browser with search, category filters, client sorting, pagination, loading/empty/error/retry states, and explicit offline/service/session-expired messages. Its server-backed Product Details screen provides the same flow-specific failure states and Retry action. Shopping Cart and Checkout now provide the same protected loading and failure handling before account-scoped cart actions and order placement. Add-to-basket, account-scoped cart persistence, live checkout, server order confirmation, order history, status tracking, order details, and reorder are implemented.
- **Home, category listing, and search results:** Home's category strip now comes from the protected catalog, and its search/category controls open the shared discovery browser with an initial query/category. Sample products, fabricated result counts, and inactive delivery/offers preview sections are removed. Live authorized device verification remains pending.
- **Staff orders:** Live history, tracking, refresh, cancellation, server-backed order details, and validated reorder are implemented. Order History now distinguishes offline failures, service failures, and expired sessions with a separate Retry action.
- **Help and order support:** Staff can select an owned order, submit an issue with a message, receive a saved reference, and see their request status. The API also exposes an administrator-only request list; staff response handling and college support hours remain pending.
- **Supplier/admin fulfillment:** Role-routed supplier order actions, supplier product list, add-product submission, edit-product flow, and administrator order oversight are implemented in code. Get Started has explicit Supplier and Administrator sign-in entries, both using the shared Clerk/server gate. Supplier invitations/onboarding and live authorized sign-in verification remain pending.
- **Notifications:** Implemented as a protected server-backed in-app order inbox; push delivery remains subject to college-approved Firebase configuration.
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
| 9 | Order confirmation | Clear confirmation, order reference, pickup location/window, amount due at pickup, and route to tracking. |
| 10 | Active order tracking | One vertical status timeline from placed through accepted/preparing/ready/completed, with pickup instructions and support access. |
| 11 | Order history | Searchable chronological list with order reference, date, total, pickup point, and concise state. |
| 12 | Order details | Item/quantity/price snapshot, status timeline, pickup information, payment state, cancellation eligibility, and order-linked support. |
| 13 | Help and order support | Implemented as an order-linked request form with issue type, message, saved reference, and request status. Response workflow and published support hours remain pending college approval. |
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
