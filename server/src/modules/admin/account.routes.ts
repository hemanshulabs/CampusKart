import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { validateAccountChange } from './account.validation.js';

const accountAdminRoutes = new Hono<AppEnv>();
accountAdminRoutes.use('*', requireClerkSession);
accountAdminRoutes.use('*', requireActiveCampusAccount);
accountAdminRoutes.use('*', requireCampusRole('administrator'));

type AccountRow = {
  clerk_user_id: string;
  role: 'staff' | 'supplier' | 'administrator';
  status: 'pending' | 'active' | 'suspended' | 'deactivated';
  display_name: string | null;
  contact_email: string | null;
  supplier_id: string | null;
  updated_at: string;
};

function accountResponse(account: AccountRow) {
  return {
    clerkUserId: account.clerk_user_id,
    role: account.role,
    status: account.status,
    displayName: account.display_name,
    contactEmail: account.contact_email,
    supplierId: account.supplier_id,
    updatedAt: account.updated_at,
  };
}

accountAdminRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const status = context.req.query('status')?.trim();
  const result = await queryDatabase<AccountRow>(databaseUrl,
    `SELECT clerk_user_id, role, status, display_name, contact_email, supplier_id, updated_at
     FROM campus_accounts
     WHERE ($1 = '' OR status = $1)
     ORDER BY display_name NULLS LAST, clerk_user_id`,
    [status ?? ''],
  );
  return context.json({ accounts: result.rows.map(accountResponse) });
});

accountAdminRoutes.patch('/:clerkUserId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const targetUserId = context.req.param('clerkUserId');
  const actorUserId = context.get('clerkUserId');
  if (targetUserId === actorUserId) {
    return context.json({ error: 'Administrators cannot change their own role or status' }, 409);
  }

  let body: { role?: unknown; status?: unknown; supplierId?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  try {
    validateAccountChange(body);
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }
  if (body.role === undefined && body.status === undefined && !Object.hasOwn(body, 'supplierId')) {
    return context.json({ error: 'At least one account field must be changed' }, 400);
  }

  const current = await queryDatabase<AccountRow>(databaseUrl,
    `SELECT clerk_user_id, role, status, display_name, contact_email, supplier_id, updated_at
     FROM campus_accounts WHERE clerk_user_id = $1`,
    [targetUserId],
  );
  const existing = current.rows[0];
  if (!existing) return context.json({ error: 'Account not found' }, 404);
  const nextRole = (body.role as AccountRow['role'] | undefined) ?? existing.role;
  const nextStatus = (body.status as AccountRow['status'] | undefined) ?? existing.status;
  const nextSupplierId = Object.hasOwn(body, 'supplierId')
    ? (body.supplierId as string | null)
    : existing.supplier_id;
  if (nextRole === 'supplier' && !nextSupplierId) {
    return context.json({ error: 'A supplier account requires supplierId' }, 400);
  }
  if (nextRole !== 'supplier' && nextSupplierId) {
    return context.json({ error: 'Only supplier accounts may have supplierId' }, 400);
  }

  if (nextRole === 'supplier') {
    const organization = await queryDatabase<{ status: string }>(databaseUrl,
      'SELECT status FROM supplier_organizations WHERE id = $1', [nextSupplierId]);
    if (!organization.rows[0]) return context.json({ error: 'Supplier organization not found' }, 400);
    if (nextStatus === 'active' && organization.rows[0].status !== 'active') {
      return context.json({ error: 'Approve the supplier organization before activating its account' }, 409);
    }
  }

  const result = await queryDatabase<AccountRow>(databaseUrl,
    `UPDATE campus_accounts
     SET role = $2, status = $3, supplier_id = $4, updated_at = NOW()
     WHERE clerk_user_id = $1
     RETURNING clerk_user_id, role, status, display_name, contact_email, supplier_id, updated_at`,
    [targetUserId, nextRole, nextStatus, nextSupplierId],
  );
  const updated = result.rows[0]!;
  await queryDatabase(databaseUrl,
    `INSERT INTO access_audit_events
       (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
     VALUES ($1, $2, 'campus_account', $3, 'account_updated', $4, $5::jsonb)`,
    [crypto.randomUUID(), actorUserId, targetUserId, (body.reason as string).trim(), JSON.stringify({
      role: { from: existing.role, to: updated.role },
      status: { from: existing.status, to: updated.status },
      supplierId: { from: existing.supplier_id, to: updated.supplier_id },
    })],
  );
  return context.json({ account: accountResponse(updated) });
});

export { accountAdminRoutes };
