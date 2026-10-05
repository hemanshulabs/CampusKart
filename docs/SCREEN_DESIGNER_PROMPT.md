# CampusKart — Designer Agent Prompt

Copy the prompt below into your design agent. It requests design artifacts only; do not implement Flutter or backend code.

---

## Prompt

You are the product designer for **CampusKart**, a private Android shopping app for authorized K. K. Wagh College staff. Design the complete set of **pending application screens** listed below. Produce screen designs and reusable design-system notes only. Do not write Flutter, backend, database, or authentication code.

### Product context

CampusKart helps authorized college staff find and order vegetables, fruits, groceries, stationery, office supplies, and beverages for campus use. Staff search products, build a basket, submit orders, select campus pickup, track fulfillment, and review order history. Approved suppliers maintain their own catalog, price, and stock and fulfill assigned orders. Administrators manage access, suppliers, catalog, orders, payments, and audit records.

The app is restricted to approved users and the college network or approved VPN. Clerk authenticates users through the Hono server; Neon is used by the server. The app must never imply that a client-side screen grants access or determines a role. Do not show Clerk or Neon setup details to end users.

### Work already designed

The app already has visual previews for:

- Branded splash / launch screen
- Staff sign-in screen
- Access information / help screen

Do not redesign these three screens. Use them as the established visual baseline. The separate **Access restricted** outcome screen in the pending list below is still required: it handles a server-denied account or a campus-network restriction after an access check.

### Reference material and visual direction

Review the supplied images in `refrence/` before designing:

- `DoorDash iOS 11.png` — use as a reference for a clear search-led home, compact category shortcuts, product discovery, and persistent navigation.
- `DoorDash iOS 21.png` — use as a reference for scannable catalog/category layouts and compact product cards.
- `DoorDash iOS 18.png` — use as a reference for hierarchy on a product or supplier detail view.

Borrow useful hierarchy and interaction patterns, not DoorDash branding, assets, copy, prices, ratings, promotions, or exact layouts. CampusKart should feel like a dependable campus provisions service: warm off-white backgrounds, forest-green primary actions, subtle produce-inspired accents, restrained surfaces, clean typography, and practical information density. Match the existing preview screens' palette and rounded-card language. Do not use emoji as product photography, invented discounts, fake reviews, or decorative gradients.

Design for Android phones first, including small phone heights, keyboard visibility, system bars, and one-handed reach. Show how key layouts adapt to wider phones and tablets where appropriate. Use accessible contrast, scalable text, explicit labels for icons, screen-reader-friendly status, and touch targets of at least 48 dp. Use realistic but clearly fictional sample names and data; never use real staff identities or credentials.

### Pending screens to design

Design every screen in this list. Keep the screen names and numbering so the files map directly to `docs/SCREENS.md`.

#### Shared access and staff shopping

**2. Access restricted** — Show distinct outcomes for (a) an account that is not approved and (b) a request made off the college network without the approved VPN. Explain the next step for each. Do not reveal whether a particular email address exists or was invited. Provide a safe return-to-sign-in action.

**3. Home and product discovery** — Campus context, product search, category shortcuts, pickup cutoff/window, preview of available products, price/unit/stock, and basket access. Design a production-state concept; label any example data as illustrative.

**4. Product search results** — Search query, removable filters, result count, sorting, scannable result cards, clear-filter action, and a useful no-results state.

**5. Product category listing** — Category name, sort/filter controls, availability, and consistent product cards. Show how category selection and an empty category result work.

**6. Product details** — Product image or neutral category placeholder, name, supplier, price/unit, stock, quantity control, and add-to-basket action. Make supplier-specific availability clear.

**7. Shopping cart** — Editable quantities, price and unit, availability changes, subtotal, remove-item behavior, and a clear continue-to-checkout action. Indicate when price or stock needs revalidation.

**8. Checkout and pickup details** — Order summary, configured campus pickup point/window, pay-at-pickup note, and a final price/stock review before submission. Do not include card-entry fields.

**9. Order confirmation** — Clear success state, order reference, pickup location/window, amount due at pickup, and route to order tracking.

**10. Active order tracking** — Vertical status timeline from placed through accepted, preparing, ready, and completed; pickup instructions and support access.

**11. Order history** — Chronological order list with reference, date, total, pickup point, concise status, and useful empty state.

**12. Order details** — Item and quantity/price snapshot, status timeline, pickup details, payment status, cancellation eligibility, and order-linked support.

**13. Help and order support** — Select an order and issue type, write a short message, submit, and show the support reference and response expectations. Use a placeholder for support hours until the college confirms them.

**14. Notifications** — In-app order updates grouped by date, read/unread distinction, and empty state. Push previews must remain generic and contain no order details or personal data.

**15. Staff profile and sign out** — Staff account identity, access state, notification preference, help link, and sign out. Do not allow self-service role changes.

#### Supplier workspace

**16. Supplier sign in** — Reuse the established staff sign-in language and components, adapted to an invitation-only supplier account. No open registration or role picker.

**17. Supplier dashboard** — Assigned orders today, stock needing attention, catalog review state, and next pickup cutoff. Keep actions focused on supplier work.

**18. Supplier product list** — Search and status filters for draft, pending review, published, and paused products; show price and stock.

**19. Add product** — Product name, category, unit, price, stock, approved-image placeholder, validation, and save-as-pending-review outcome.

**20. Edit product, price, and stock** — Clear separation between catalog/price edits and stock adjustment. Show review state and last-change attribution.

**21. Supplier order queue** — Assigned orders grouped by new, accepted, preparing, and ready; include item availability and pickup cutoff.

**22. Supplier order details and fulfillment update** — Order snapshot and permitted status actions. A substitute is only a proposal pending staff approval.

**23. Supplier profile** — Approved supplier organization, contact/support details, authorized team members, and sign out. Supplier users cannot change organization access.

#### Administrator workspace

**24. Administrator sign in** — Reuse the established sign-in pattern. Admin status comes from server-owned role data; never add a role selector.

**25. Administrator dashboard** — Pending supplier and catalog reviews, orders needing attention, access requests, and reconciliation work.

**26. User and staff access management** — Search users; show active/inactive status and role; invite only after roster verification; change access with a reason; and show session revocation on deactivation.

**27. Supplier approvals and management** — Verify supplier organization/contact, approve or suspend membership, and review authorized supplier users.

**28. Catalog review queue** — Review product details, price/unit, image, and stock; approve, return for correction, or reject with a reason.

**29. Product and category management** — Search catalog, manage categories, pause listings, inspect price/stock history, and show supplier ownership.

**30. Order management** — Filter by date, supplier, status, or issue; inspect order transitions; resolve exceptions with a recorded reason.

**31. Payment and reconciliation records** — Record pay-at-pickup settlement/reference, reconcile totals, and review refund eligibility. Never show or store card credentials.

**32. Audit log** — Searchable append-only events with actor, action, entity, time, and changed fields. Exclude secrets and session tokens.

### Navigation and flows

Use consistent role-specific bottom navigation with no role picker:

- Staff: **Shop, Orders, Cart, Profile**. Put notifications and support in sensible, discoverable places.
- Suppliers: **Overview, Products, Orders, Profile**.
- Administrators: **Overview, Catalog, Orders, More**. More links to users, suppliers, payment records, and audit log.

Design the connected task flows, not isolated artboards:

- Staff: access check → shop/search → product details → cart → pickup checkout → confirmation → tracking/history.
- Supplier: dashboard → product review/update or assigned order → fulfillment update.
- Administrator: access/supplier approval → catalog review → order oversight → payment reconciliation → audit history.

### Shared states and product rules

Provide reusable patterns and representative screen examples for loading, empty, error with retry, offline, expired session, maintenance, validation error, and successful action. On restricted areas, distinguish account approval from campus-network requirements without disclosing account existence.

Do not imply offline order submission. Catalog, prices, and stock must be confirmed with the server before checkout. Do not silently substitute items or change a total. Cancellation after supplier acceptance requires review. Payment in the MVP is handled at pickup using the college-approved method; the app records payment status/reference only and never collects card data.

Operational details in the brief (single pickup point, 09:00–16:00 working-day window, 13:00 cutoff, payment and support arrangements) are planning defaults pending college approval. Use clearly marked configurable content in designs; do not invent a real campus address, support contact, or final policy.

### Design deliverables

1. Create one clearly named artboard/frame for each pending screen, using the exact number and name above.
2. Group screens by Staff, Supplier, Administrator, and Shared states. Include the three existing entry screens only as small reference thumbnails or linked references; do not spend time redesigning them.
3. Include the main happy path and the important empty/error/restricted states described above.
4. Define a compact reusable component sheet: typography, spacing, colors, buttons, fields, cards, product rows, status chips, navigation, dialogs, and banners.
5. Add short interaction annotations for transitions, validation, destructive confirmations, and role-specific navigation.
6. Keep the screen inventory traceable to `docs/SCREENS.md`; call out any assumptions or policy decisions that need college confirmation instead of inventing answers.

Before finishing, check that every pending numbered screen (2–32) has a design, all three roles have distinct authorized workspaces, and no screen suggests that local UI checks provide security.

---
