# College demo payment and push setup

These are optional integrations until their external accounts are configured. Checkout, pay-at-pickup and the in-app order inbox remain usable without them. No real payment keys are accepted by this integration.

## Razorpay test payments

Keep migrations and deployment for the final rollout. Local development and the automated payment tests do not need a provider account. From `server/`, run `npm run payments:check` to validate local settings without contacting Razorpay or printing secrets. It checks the test key format and presence of a separate webhook secret. Only a real test-mode checkout proves that the credentials work.

### Final rollout and device checks

1. In your Razorpay account, select **Test mode** and generate test API keys. Put `RAZORPAY_KEY_ID` and `RAZORPAY_KEY_SECRET` in the ignored `server/.env` alongside a separate `RAZORPAY_WEBHOOK_SECRET`. The ID must start with `rzp_test_`. Do not put the secret in Flutter or send it in chat.
2. Set test payment capture to automatic. A merely authorized payment is deliberately not reported as paid; capture must be confirmed by the server.
3. Apply the complete database schema from `server/` using `npm run db:migrate`. It is atomic and includes payment, support, push tables and order/payment functions. `node scripts/apply-integration-schema.mjs --check` is a read-only integration check. The narrower `--apply` mode requires the base schema first.
4. Configure the three Razorpay values as Cloudflare **staging Worker secrets**, not `wrangler.jsonc` variables. `server/.env` is for local Node development and does not automatically configure a deployed Worker. Use `npx wrangler secret put RAZORPAY_KEY_ID --env staging`, then the same command for `RAZORPAY_KEY_SECRET` and `RAZORPAY_WEBHOOK_SECRET`. Enter values at the secure prompts.
5. In the Razorpay test dashboard, add a webhook pointing to your staging API's `/api/v1/webhooks/razorpay`. Set its signing secret to the Worker secret above. Subscribe to `payment.captured` and `refund.processed`.
6. Staff place an order normally, then open **Payment options** on confirmation, or **Payment status and options** on Order details. They can pay at pickup or select **Pay online — test mode** while the order is still placed. The amount comes from the server's stored order, never the app input.
7. After online checkout starts, the order is marked as online payment. Do not collect payment again at pickup. Refresh after a failed or cancelled checkout. A verified failed attempt can reuse the existing provider order. A pending authorization shows Processing and blocks another checkout. If provider order creation fails before the app receives an order, the server releases its reservation. An interrupted reservation may take one minute to expire. Fulfillment is blocked until payment is captured and verified.
8. For cancelled paid orders, the administrator reviews support and makes a **full test refund in the Razorpay dashboard**. The signed refund webhook or staff **Refresh payment status** verifies the resulting full refund. The administrator's manual ledger editor cannot fabricate online paid/refunded states. Partial refunds and in-app refund initiation are not implemented.

For final acceptance use one fresh order per case and verify the administrator ledger after every status change.

| Case | Expected result |
|---|---|
| Test checkout succeeds | Only verified capture changes status to paid. No further payment button appears. |
| Checkout cancelled or failed | The original order remains available. Refresh before retrying. No second campus order is created. |
| App closed during checkout | Reopen order details and refresh. Sync recovers a captured payment without the SDK callback. |
| Delayed capture | Processing blocks a new attempt. Refresh after confirmation to see paid. |
| Repeated signed delivery | A repeated event does not create another ledger event for the same payment and status. |
| Paid order cancelled | Administrator reconciliation flags refund review. Issue a full test refund in the dashboard and refresh to verify refunded status. |
| Pay at pickup | No online payment is required. The administrator can reconcile the pickup record. |

Tests with mocked provider responses do not prove live capture/refund behavior.

Dependencies: `razorpay_flutter` opens the provider checkout only; server code uses authenticated HTTPS and Web Crypto HMAC verification. CampusKart never collects or stores card details. Provider documentation: [Flutter integration](https://razorpay.com/docs/payments/payment-gateway/flutter-integration/standard/integration-steps/), [webhook validation](https://razorpay.com/docs/webhooks/validate-test/).

## Firebase Android push

The app works without Firebase configuration. During local development, run `npm run push:check` from `server/` to check the Android package, project IDs and server key format offline. The command prints no secrets and makes no network requests. Missing account settings are expected until final setup. The automated tests use simulated devices, HTTP responses and database queries.

### Final Firebase setup and device checks

1. Create/select a Firebase project under your own account. Add an Android app with package **`edu.kkwagh.campus_kart`**. Firebase Authentication is not used; Clerk remains the identity provider.
2. Download that app's `google-services.json` to **`android/app/google-services.json`**. The file is ignored by Git. The Google Services Gradle plugin is applied only when this file exists; builds without Firebase remain supported.
3. Enable the Firebase Cloud Messaging HTTP v1 API. Create a service-account key with permission to send FCM messages for this project. Keep its private JSON outside source control. Configure its compact JSON as the staging Worker secret **`FIREBASE_SERVICE_ACCOUNT_JSON`**. For local Node development, use the same name in ignored `server/.env`.
4. Rebuild/install the Android app after adding `google-services.json`. Sign in as approved staff. On the first Home visit, the app asks for Android notification permission if needed. The app uses `path_provider` to keep an empty marker in app-private storage so returning to Home does not repeat the request. The marker contains no user or token data. If you decline, the inbox still works. Retry using the **Enable Android push notifications** bell in Notifications or enable notifications in Android settings.
5. Change that staff user's order status with an approved administrator/supplier. Confirm the staff phone receives a generic update. Push notifications do not include names, order references, prices or item details; details require authenticated access in the app.
6. Verify foreground updates, background Android notifications, notification taps after backgrounding and terminating the app, token rotation, permission revocation, sign-out and a second staff account on the same device. Confirm that the signed-in staff member sees only their own inbox. Signed-out tokens are deregistered best-effort and invalidated through FCM. Test on a device/emulator with Google Play services.

Dependencies: `firebase_core` initializes the configured Android app; `firebase_messaging` requests permission and receives/rotates tokens. Only approved staff can register device tokens; the server derives token ownership from the authenticated session. The Worker mints short-lived OAuth credentials using Web Crypto; no private Firebase key belongs in Flutter. Push delivery is best-effort; the durable in-app inbox remains authoritative. Taps open the inbox after server-approved staff sign-in. A foreground message refreshes the visible inbox or offers an Open inbox action. No order identifier is sent through push. On resume the app checks permission and retries registration. Rotation replaces the previous token for the same account. The server removes tokens reported as unregistered by FCM. Supplier/admin push subscriptions and guaranteed retry delivery are not implemented.

Firebase documentation: [Flutter client setup](https://firebase.google.com/docs/cloud-messaging/flutter/get-started), [HTTP v1 sending](https://firebase.google.com/docs/cloud-messaging/send/v1-api).
