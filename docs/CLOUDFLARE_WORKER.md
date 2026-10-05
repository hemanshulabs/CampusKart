# CampusKart Hono Worker deployment

The CampusKart API is Hono application code exported from [`server/src/worker.ts`](../server/src/worker.ts). The Node entry point remains available for local API development, but Cloudflare uses the Worker entry point through [`server/wrangler.jsonc`](../server/wrangler.jsonc).

## Local Worker validation

From `server/`:

```powershell
npm run typecheck
npx wrangler types --env staging --check
npm run worker:check:staging
npm run worker:check:production
```

The Worker has distinct `staging` and `production` names plus a non-secret `APP_ENVIRONMENT` marker in `wrangler.jsonc`. It reads `DATABASE_URL`, Clerk keys, and `CLERK_AUTHORIZED_PARTIES` from Worker environment bindings. Keep those as Wrangler secrets or approved environment configuration; do not put values in `wrangler.jsonc`.

For Worker-local development, copy `server/.dev.vars.example` to `server/.dev.vars` and supply only non-production secrets. The copied file is ignored by Git and is not used for deployed Workers.

## Deployment

Authenticate Wrangler, then configure secrets separately for each target environment:

```powershell
npx wrangler login
npx wrangler secret put DATABASE_URL --env staging
npx wrangler secret put CLERK_SECRET_KEY --env staging
npx wrangler secret put CLERK_JWT_KEY --env staging
npx wrangler secret put CLERK_PUBLISHABLE_KEY --env staging
npx wrangler secret put CLERK_AUTHORIZED_PARTIES --env staging
npm run worker:deploy:staging
```

Repeat with `--env production` only after the college hosting/network approval and production secrets are ready. The current local `server/.env` is for Node development and is not automatically used by a deployed Worker.

## Release configuration contract

Before a production release, the named college deployment owner must complete this checklist outside source control:

1. Confirm the approved production Worker hostname and the Android `API_BASE_URL` ending in `/api/v1`.
2. Set `DATABASE_URL`, `CLERK_SECRET_KEY`, `CLERK_JWT_KEY`, `CLERK_PUBLISHABLE_KEY`, and `CLERK_AUTHORIZED_PARTIES` interactively as **production** Wrangler secrets. Never pass values as command-line arguments or add them to `wrangler.jsonc`.
3. Confirm the production Clerk allowed parties, Neon database, gateway/network controls, monitoring path, and account-approval process are all production-specific.
4. Run `npm run worker:check:production`, then deploy through the approved owner account. Run liveness/readiness and authorized-role smoke tests from the approved network afterward.
5. Build the Android release with the approved non-secret `API_BASE_URL` using the protected release environment. The endpoint is build configuration, not a Flutter source constant; Clerk/Neon secrets must never be supplied to Flutter.

No production hostname, secret, or deployment has been configured by this repository. The contract exists so that staging and production cannot be confused during the owner-led release.

The Worker currently uses the Neon serverless HTTP driver, which is compatible with Workers. For production latency and connection pooling, configure Cloudflare Hyperdrive for the Neon database before production rollout and replace the Worker database binding accordingly.
