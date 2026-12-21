# CampusKart operations runbook

This runbook is a code-side operational baseline. It is not proof that production monitoring, backups, contacts, or recovery access have been configured. Complete the owner fields in [`PHASE1_APPROVAL_CHECKLIST.md`](PHASE1_APPROVAL_CHECKLIST.md) before handling real staff data.

## Ownership and escalation

| Responsibility | Named owner | Escalation route | Status |
|---|---|---|---|
| Service and gateway | College IT: pending | College IT incident channel: pending | Requires written approval |
| Database backup and restore | Database owner: pending | Neon/college database escalation: pending | Requires approved storage and access |
| Staff/supplier support | Support owner: pending | CampusKart support contact: pending | Do not advertise until assigned |
| Security incident lead | Incident owner: pending | College security escalation: pending | Requires written approval |
| Payment reconciliation | Finance/operations owner: pending | Approved college process: pending | Pay-at-pickup; optional Razorpay test integration |

Do not put names, phone numbers, secret values, connection strings, or Clerk tokens in this document.

## Monitoring baseline

Cloudflare Worker observability is enabled in `server/wrangler.jsonc`. Configure an external monitor from the approved college network/gateway after production deployment:

| Check | Endpoint | Expected response | Alert condition |
|---|---|---|---|
| Liveness | `GET /api/v1/health` | `200`, `status: ok` | Two consecutive failures or an unexpected response |
| Database readiness | `GET /api/v1/health/ready` | `200`, `status: ready`, `dependency: neon` | Any `503` for more than five minutes |
| Worker errors | Cloudflare observability | No sustained server-error increase | Investigate 5xx spike or authentication failure spike |
| Database capacity | Approved Neon console | Within college-approved usage limits | Follow owner-defined capacity threshold |

Both health responses send `Cache-Control: no-store` and include `checkedAt`. Readiness intentionally reports no database details, connection strings, or stack traces. It must be restricted to the approved monitoring path at the production gateway if public probing is not allowed.

## Routine checks

Each business day, the assigned operator should:

1. Confirm liveness and readiness from the approved monitoring path.
2. Review Worker error trends and failed authentication/authorization patterns without recording tokens or personal data in tickets.
3. Confirm the latest backup completed in the approved separate location.
4. Review the administrator audit log for unexpected role, supplier, catalog, order, or payment changes.
5. Escalate failed readiness, unusual authorization denials, or reconciliation anomalies through the approved college route.

Each quarter, the database owner must perform and document a restore exercise in an isolated approved environment. Never restore production data over the active production database as a test.

## Backup and restore procedure

1. The approved database owner verifies that encrypted daily backups reach the approved separate location and records backup completion outside this repository.
2. Before a restore, declare an incident, identify the recovery point objective, and preserve the current database/audit evidence according to the college retention policy.
3. Restore to an isolated database or approved point-in-time recovery target; keep its connection string out of source control and app clients.
4. Apply the version-controlled schema using `npm run db:migrate` only after confirming the target database and change authorization.
5. Run `GET /api/v1/health/ready`, then perform approved administrator and staff smoke tests using non-production test accounts.
6. Compare record counts, order/payment state samples, and audit-event continuity with the recovery plan. Obtain the database owner’s approval before switching traffic.
7. Record the exercise/incident result, recovery point, duration, approver, and follow-up work in the college’s approved incident system.

No backup job, storage location, recovery credential, or traffic switch is configured by this repository.

## Incident response

### Availability or database outage

1. Confirm the health and readiness result from the approved monitoring path.
2. Check Worker observability and the approved Neon status/owner channel.
3. Freeze nonessential administrative changes while order/payment state is uncertain.
4. Notify the named service owner and support owner; publish only approved staff-facing status text.
5. Restore only under the backup procedure above, then document impact and resolution.

### Suspected credential compromise or unauthorized access

1. Treat the signal as an incident; preserve timestamps and audit records without copying credentials into tickets.
2. Block affected access at the approved gateway and disable affected CampusKart accounts where appropriate.
3. Revoke affected Clerk sessions and rotate affected Clerk, database, Worker, or gateway credentials through their managed consoles.
4. Review the administrator audit log and platform observability for scope; involve the college security owner.
5. Validate recovery with the owner, document affected data/actions, and complete corrective actions before reopening access.

### Data-integrity or payment-reconciliation issue

1. Pause the affected payment/order transition and retain the associated audit records.
2. Compare the order, payment record, settlement reference, and audit event with the approved college process.
3. Escalate to the named finance/operations owner; do not capture card details or alter records without an audit reason.
4. Use an administrator correction only when authorized, then document the resolution in the college system.

## Change and release guardrails

- Test typechecks and automated tests before deployment. Production deployment, secrets, and network policies require a named college owner.
- Apply schema migrations only to the explicitly approved target and verify readiness afterward.
- Keep production endpoints, secret names, and credentials in approved deployment configuration, never Flutter code or repository files.
- Maintain a rollback plan before deploy: identify the previous Worker version, migration compatibility, operator, and decision authority.
- This runbook must be reviewed after an incident, backup restore exercise, or material change to identity, payments, hosting, or network controls.
