import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';

const paymentAdminRoutes = new Hono<AppEnv>();
paymentAdminRoutes.use('*', requireClerkSession);
paymentAdminRoutes.use('*', requireActiveCampusAccount);
paymentAdminRoutes.use('*', requireCampusRole('administrator'));

type PaymentRow = { order_id: string; order_reference: string; total_minor: number; order_status: string; method: string; status: string; reference: string | null; updated_at: string };
const response = (row: PaymentRow) => ({ orderId: row.order_id, orderReference: row.order_reference, totalMinor: row.total_minor, orderStatus: row.order_status, method: row.method, status: row.status, reference: row.reference, updatedAt: row.updated_at });

paymentAdminRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const status = context.req.query('status')?.trim() ?? '';
  if (status && !['pending', 'paid', 'refunded', 'failed'].includes(status)) return context.json({ error: 'Unknown payment status filter' }, 400);
  const result = await queryDatabase<PaymentRow>(databaseUrl, `
    SELECT o.id AS order_id, o.order_reference, o.total_minor, o.status AS order_status,
           COALESCE(p.method, 'pay_at_pickup') AS method, COALESCE(p.status, 'pending') AS status, p.reference, COALESCE(p.updated_at, o.updated_at) AS updated_at
    FROM orders o LEFT JOIN payment_records p ON p.order_id = o.id
    WHERE ($1 = '' OR COALESCE(p.status, 'pending') = $1)
    ORDER BY COALESCE(p.updated_at, o.updated_at) DESC LIMIT 100`, [status]);
  return context.json({ payments: result.rows.map(response) });
});

paymentAdminRoutes.patch('/:orderId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let body: { status?: unknown; reference?: unknown; reason?: unknown } = {};
  try { body = await context.req.json<typeof body>(); } catch { return context.json({ error: 'Request body must be valid JSON' }, 400); }
  if (body.status !== 'pending' && body.status !== 'paid' && body.status !== 'refunded' && body.status !== 'failed') return context.json({ error: 'Unknown payment status' }, 400);
  if (typeof body.reason !== 'string' || body.reason.trim().length < 3) return context.json({ error: 'A reason of at least 3 characters is required' }, 400);
  if (body.reference !== undefined && body.reference !== null && typeof body.reference !== 'string') return context.json({ error: 'reference must be text or null' }, 400);
  const orderId = context.req.param('orderId');
  const existingOrder = await queryDatabase<{ id: string }>(databaseUrl, 'SELECT id FROM orders WHERE id = $1', [orderId]);
  if (!existingOrder.rows[0]) return context.json({ error: 'Order not found' }, 404);
  await queryDatabase(databaseUrl, `INSERT INTO payment_records (order_id) VALUES ($1) ON CONFLICT (order_id) DO NOTHING`, [orderId]);
  const result = await queryDatabase<PaymentRow>(databaseUrl, `
    WITH updated AS (UPDATE payment_records SET status = $2, reference = $3, updated_by_clerk_user_id = $4, updated_at = NOW() WHERE order_id = $1 AND method = 'pay_at_pickup' RETURNING order_id, method, status, reference, updated_at)
    SELECT u.order_id, o.order_reference, o.total_minor, o.status AS order_status, u.method, u.status, u.reference, u.updated_at FROM updated u JOIN orders o ON o.id = u.order_id`,
    [orderId, body.status, typeof body.reference === 'string' ? body.reference.trim() || null : null, context.get('clerkUserId')]);
  const record = result.rows[0];
  if (!record) return context.json({ error: 'Online payments are provider-verified. Use Razorpay test dashboard for refunds.' }, 409);
  await queryDatabase(databaseUrl, `INSERT INTO access_audit_events (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields) VALUES ($1, $2, 'payment_record', $3, 'payment_updated', $4, $5::jsonb)`, [crypto.randomUUID(), context.get('clerkUserId'), orderId, body.reason.trim(), JSON.stringify({ status: record.status, reference: record.reference })]);
  return context.json({ payment: response(record) });
});

export { paymentAdminRoutes };
