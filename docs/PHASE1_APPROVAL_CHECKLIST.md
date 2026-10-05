# Phase 1 approval checklist

Phase 1 working policies are documented in `docs/TODO.md`. The following items require named college owners and written approval; they must not be marked complete from code-only checks.

## Identity, roster, supplier, and deactivation

- College policy owner: ____________________
- Roster owner and verification process: ____________________
- Supplier onboarding approver: ____________________
- Deactivation/session-revocation owner: ____________________
- Approval date and reference: ____________________

## Campus network and hosting

- Approved staff Wi-Fi CIDRs: ____________________
- Approved VPN CIDRs: ____________________
- Trusted hosting gateway: ____________________
- Gateway strips client-supplied forwarding headers: Yes / No
- Hosting owner and incident contact: ____________________
- Written IT approval reference: ____________________

The API must receive traffic only from the approved gateway. Do not trust `X-Forwarded-For` or similar client-provided headers until this contract is enforced at the gateway.

## Operations, pickup, support, and suppliers

- Collection point: ____________________
- Working days/hours: ____________________
- Same-day cutoff: ____________________
- Pickup handoff procedure: ____________________
- Support hours/contact: ____________________
- Refund/payment reconciliation owner: ____________________
- Supplier responsibility and catalog-review owner: ____________________
- Approval references: ____________________

## Privacy, retention, backups, accessibility, and notifications

- Data-retention schedule: ____________________
- Privacy/legal reviewer: ____________________
- Backup location and owner: ____________________
- Restore-test schedule: ____________________
- Incident escalation times/contact: ____________________
- Accessibility reviewer: ____________________
- Firebase/Android push approval and owner: ____________________
- Approval references: ____________________

## Code-side evidence completed

- Server-owned Clerk/account role checks are implemented.
- Supplier/admin catalog, account, audit, order-notification, and service-schedule modules are implemented.
- Runtime service settings are defined in `server/.env.example` and must be replaced with approved production values.
- Neon schema additions still require applying the migration to the approved database and verifying live connectivity.

## Applying the approved Neon schema

From `server/`, configure `DATABASE_URL` outside source control and run:

```text
npm run db:migrate
npm run typecheck
```

The migration command reads only `src/db/schema.sql`, applies idempotent `CREATE TABLE/INDEX IF NOT EXISTS` statements, and never prints the connection string. Run it only against the approved database after the Phase 1 owners sign off.
