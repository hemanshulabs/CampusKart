import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import {
  validateSupplierCreate,
  validateSupplierStatusChange,
  type SupplierOrganizationStatus,
} from './supplier.validation.js';

const supplierAdminRoutes = new Hono<AppEnv>();
supplierAdminRoutes.use('*', requireClerkSession);
supplierAdminRoutes.use('*', requireActiveCampusAccount);
supplierAdminRoutes.use('*', requireCampusRole('administrator'));

type SupplierRow = {
  id: string;
  name: string;
  contact_name: string | null;
  contact_email: string | null;
  status: SupplierOrganizationStatus;
  updated_at: string;
  member_count: number;
};

function supplierResponse(supplier: SupplierRow) {
  return {
    id: supplier.id,
    name: supplier.name,
    contactName: supplier.contact_name,
    contactEmail: supplier.contact_email,
    status: supplier.status,
    updatedAt: supplier.updated_at,
    memberCount: Number(supplier.member_count),
  };
}

supplierAdminRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const status = context.req.query('status')?.trim() ?? '';
  const result = await queryDatabase<SupplierRow>(databaseUrl,
    `SELECT s.id, s.name, s.contact_name, s.contact_email, s.status, s.updated_at,
            COUNT(a.clerk_user_id)::int AS member_count
     FROM supplier_organizations s
     LEFT JOIN campus_accounts a ON a.supplier_id = s.id AND a.role = 'supplier'
     WHERE ($1 = '' OR s.status = $1)
     GROUP BY s.id
     ORDER BY s.name`,
    [status],
  );
  return context.json({ suppliers: result.rows.map(supplierResponse) });
});

supplierAdminRoutes.post('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let body: { name?: unknown; contactName?: unknown; contactEmail?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  let input: ReturnType<typeof validateSupplierCreate>;
  try {
    input = validateSupplierCreate(body);
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }
  const id = crypto.randomUUID();
  const result = await queryDatabase<SupplierRow>(databaseUrl,
    `INSERT INTO supplier_organizations (id, name, contact_name, contact_email, status)
     VALUES ($1, $2, $3, $4, 'pending')
     RETURNING id, name, contact_name, contact_email, status, updated_at, 0::int AS member_count`,
    [id, input.name, input.contactName, input.contactEmail],
  );
  await queryDatabase(databaseUrl,
    `INSERT INTO access_audit_events
       (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
     VALUES ($1, $2, 'supplier_organization', $3, 'supplier_created', $4, $5::jsonb)`,
    [crypto.randomUUID(), context.get('clerkUserId'), id, input.reason,
      JSON.stringify({ name: input.name, status: 'pending' })],
  );
  return context.json({ supplier: supplierResponse(result.rows[0]!) }, 201);
});

supplierAdminRoutes.patch('/:supplierId/status', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let body: { status?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  let input: ReturnType<typeof validateSupplierStatusChange>;
  try {
    input = validateSupplierStatusChange(body);
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }
  const supplierId = context.req.param('supplierId');
  const current = await queryDatabase<{ status: SupplierOrganizationStatus }>(databaseUrl,
    'SELECT status FROM supplier_organizations WHERE id = $1', [supplierId]);
  if (!current.rows[0]) return context.json({ error: 'Supplier organization not found' }, 404);
  if (current.rows[0].status === input.status) {
    return context.json({ error: 'Supplier organization already has this status' }, 409);
  }
  const result = await queryDatabase<SupplierRow>(databaseUrl,
    `WITH updated AS (
       UPDATE supplier_organizations
       SET status = $2, updated_at = NOW()
       WHERE id = $1
       RETURNING id, name, contact_name, contact_email, status, updated_at
     )
     SELECT u.*, COUNT(a.clerk_user_id)::int AS member_count
     FROM updated u
     LEFT JOIN campus_accounts a ON a.supplier_id = u.id AND a.role = 'supplier'
     GROUP BY u.id, u.name, u.contact_name, u.contact_email, u.status, u.updated_at`,
    [supplierId, input.status],
  );
  if (input.status === 'suspended') {
    await queryDatabase(databaseUrl,
      `UPDATE campus_accounts
       SET status = 'suspended', updated_at = NOW()
       WHERE supplier_id = $1 AND role = 'supplier' AND status <> 'deactivated'`,
      [supplierId],
    );
  }
  await queryDatabase(databaseUrl,
    `INSERT INTO access_audit_events
       (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
     VALUES ($1, $2, 'supplier_organization', $3, 'supplier_status_updated', $4, $5::jsonb)`,
    [crypto.randomUUID(), context.get('clerkUserId'), supplierId, input.reason,
      JSON.stringify({ status: { from: current.rows[0].status, to: input.status } })],
  );
  return context.json({ supplier: supplierResponse(result.rows[0]!) });
});

export { supplierAdminRoutes };
