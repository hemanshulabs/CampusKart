import { neon } from '@neondatabase/serverless';
import { Hono } from 'hono';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { queryDatabase } from '../../db/pool.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import {
  canPerformOrderAction,
  hasCampusRole,
  requireCampusRole,
} from '../auth/authorization.middleware.js';
import { resolvePickupSchedule } from './service.policy.js';
import { sendOrderPush } from '../notifications/push.js';
import {
  isOrderStatus,
  isValidIdempotencyKey,
} from './order.policy.js';

const orderRoutes = new Hono<AppEnv>();
orderRoutes.use('*', requireClerkSession);
orderRoutes.use('*', requireActiveCampusAccount);

function isStaff(context: { get: (key: 'campusAccount') => AppEnv['Variables']['campusAccount'] }) {
  return hasCampusRole(context.get('campusAccount'), 'staff');
}

function isAdministrator(context: { get: (key: 'campusAccount') => AppEnv['Variables']['campusAccount'] }) {
  return hasCampusRole(context.get('campusAccount'), 'administrator');
}

function isSupplier(context: { get: (key: 'campusAccount') => AppEnv['Variables']['campusAccount'] }) {
  return hasCampusRole(context.get('campusAccount'), 'supplier');
}

type Progress = { alert?: string; portions?: unknown[]; payment_method?: string; payment_status?: string };
const progress = `(SELECT jsonb_agg(v.detail ORDER BY v.supplier_id)
  FROM campus_order_progress v WHERE v.order_id=o.id) AS portions,
  pay.method AS payment_method, pay.status AS payment_status`;

function orderResponse(order: Progress & {
  id: string;
  order_reference: string;
  status: string;
  pickup_location: string;
  pickup_window: string;
  pickup_date: string | null;
  total_minor: number;
  created_at: string;
}) {
  return {
    alert: order.alert,
    portions: order.portions ?? [],
    paymentMethod: order.payment_method,
    paymentStatus: order.payment_status,
    id: order.id,
    orderReference: order.order_reference,
    status: order.status,
    pickupLocation: order.pickup_location,
    pickupWindow: order.pickup_window,
    pickupDate: order.pickup_date,
    totalMinor: order.total_minor,
    createdAt: order.created_at,
  };
}

async function readOrder(databaseUrl: string, clerkUserId: string, orderId: string, role: string, supplierId: string | null) {
  const result = await queryDatabase<Progress & {
    id: string;
    order_reference: string;
    status: string;
    pickup_location: string;
    pickup_window: string;
    pickup_date: string | null;
    total_minor: number;
    created_at: string;
    product_id: string;
    product_name: string;
    unit_price_minor: number;
    unit: string;
    quantity: number;
  }>(databaseUrl, `
    SELECT o.id, o.order_reference, coalesce(mine.status,o.status) AS status,
           o.pickup_location,o.pickup_window,o.pickup_date::text AS pickup_date,
           coalesce(mine.subtotal_minor,o.total_minor) AS total_minor,o.created_at,
           oi.product_id,oi.product_name,oi.unit_price_minor,oi.unit,oi.quantity,
           CASE WHEN $3='supplier' THEN jsonb_build_array(mine.detail)
             ELSE (SELECT jsonb_agg(v.detail ORDER BY v.supplier_id) FROM campus_order_progress v WHERE v.order_id=o.id)
           END AS portions,pay.method AS payment_method,pay.status AS payment_status
    FROM orders o JOIN order_items oi ON oi.order_id=o.id
    LEFT JOIN payment_records pay ON pay.order_id=o.id
    LEFT JOIN campus_order_progress mine ON mine.order_id=o.id AND $3='supplier' AND mine.supplier_id=$4
    WHERE o.id=$1 AND (($3='staff' AND o.clerk_user_id=$2) OR $3='administrator'
      OR ($3='supplier' AND oi.supplier_id=mine.supplier_id))
    ORDER BY oi.product_name
  `, [orderId, clerkUserId, role, supplierId]);
  if (!result.rows[0]) return null;
  const first = result.rows[0];
  return {
    ...orderResponse(first),
    items: result.rows
      .filter((item) => item.product_id)
      .map((item) => ({
        productId: item.product_id,
        productName: item.product_name,
        unitPriceMinor: item.unit_price_minor,
        unit: item.unit,
        quantity: item.quantity,
      })),
  };
}

orderRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const account = context.get('campusAccount');
  const status = context.req.query('status')?.trim() ?? '';
  const supplierId = context.req.query('supplierId')?.trim() ?? '';
  const from = context.req.query('from')?.trim() ?? '';
  const to = context.req.query('to')?.trim() ?? '';
  const issue = context.req.query('issue')?.trim() ?? '';
  if (isAdministrator(context) && status && !isOrderStatus(status)) {
    return context.json({ error: 'Unknown order status filter' }, 400);
  }
  if (isAdministrator(context) && issue && issue !== 'cancelled') {
    return context.json({ error: 'Unknown order issue filter' }, 400);
  }
  if (isAdministrator(context) && ([from, to].some((value) => value && !/^\d{4}-\d{2}-\d{2}$/.test(value)))) {
    return context.json({ error: 'Date filters must use YYYY-MM-DD' }, 400);
  }
  const result = await queryDatabase(databaseUrl, isStaff(context) ? `
    SELECT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window, o.pickup_date::text AS pickup_date,
           o.total_minor, o.created_at, ${progress}
    FROM orders o LEFT JOIN payment_records pay ON pay.order_id=o.id
    WHERE o.clerk_user_id = $1
    ORDER BY o.created_at DESC
    LIMIT 50
  ` : isAdministrator(context) ? `
    SELECT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window, o.pickup_date::text AS pickup_date,
           o.total_minor, o.created_at, ${progress},
           NULLIF(concat_ws(' / ',
             CASE WHEN EXISTS(SELECT 1 FROM order_fulfillments f WHERE f.order_id=o.id AND f.status='rejected') THEN 'Supplier rejection' END,
             CASE WHEN EXISTS(SELECT 1 FROM support_requests sr WHERE sr.order_id=o.id AND sr.status='open') THEN 'Open complaint' END,
             CASE WHEN pay.status='failed' OR (o.status='completed' AND pay.status<>'paid')
               OR (o.status IN ('cancelled','rejected') AND pay.status='paid') THEN 'Review payment' END), '') AS alert
    FROM orders o LEFT JOIN payment_records pay ON pay.order_id=o.id
    WHERE ($1 = '' OR o.status = $1)
      AND ($2 = '' OR EXISTS (
        SELECT 1 FROM order_items oi WHERE oi.order_id = o.id AND oi.supplier_id = $2
      ))
      AND ($3 = '' OR o.created_at >= NULLIF($3, '')::date)
      AND ($4 = '' OR o.created_at < (NULLIF($4, '')::date + INTERVAL '1 day'))
      AND ($5 = '' OR ($5 = 'cancelled' AND EXISTS (SELECT 1 FROM order_fulfillments f WHERE f.order_id=o.id AND f.status IN ('cancelled','rejected'))))
    ORDER BY o.updated_at DESC
    LIMIT 100
  ` : `
    SELECT o.id,o.order_reference,v.status,o.pickup_location,o.pickup_window,o.pickup_date::text AS pickup_date,
           v.subtotal_minor AS total_minor,o.created_at,jsonb_build_array(v.detail) AS portions,
           pay.method AS payment_method,pay.status AS payment_status
    FROM orders o JOIN campus_order_progress v ON v.order_id=o.id
    LEFT JOIN payment_records pay ON pay.order_id=o.id
    WHERE v.supplier_id=$1
    ORDER BY v.updated_at DESC
    LIMIT 100
  `, isStaff(context)
    ? [context.get('clerkUserId')]
    : isSupplier(context)
    ? [account.supplier_id]
    : [status, supplierId, from, to, issue]);
  return context.json({ orders: result.rows.map((order) => orderResponse(order as never)) });
});

orderRoutes.get('/:orderId/history', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const account = context.get('campusAccount');
  const orderId = context.req.param('orderId');
  const order = await readOrder(
    databaseUrl,
    context.get('clerkUserId'),
    orderId,
    account.role,
    account.supplier_id,
  );
  if (!order) return context.json({ error: 'Order not found' }, 404);
  const result = await queryDatabase<{
    id: string; order_id: string; from_status: string | null; to_status: string; reason: string | null; created_at: string;
  }>(databaseUrl,
    `SELECT e.id,e.order_id,e.from_status,e.to_status,e.created_at,
        concat_ws(' / ',s.name,CASE WHEN $2='administrator' THEN a.display_name ELSE a.role END,e.reason) AS reason
     FROM order_status_events e LEFT JOIN supplier_organizations s ON s.id=e.supplier_id
     LEFT JOIN campus_accounts a ON a.clerk_user_id=e.actor_clerk_user_id
     WHERE e.order_id=$1 AND ($2<>'supplier' OR e.supplier_id IS NULL OR e.supplier_id=$3)
     ORDER BY e.created_at DESC`,
    [orderId,account.role,account.supplier_id],
  );
  return context.json({ events: result.rows.map((event) => ({
    id: event.id,
    orderId: event.order_id,
    fromStatus: event.from_status,
    toStatus: event.to_status,
    reason: event.reason,
    createdAt: event.created_at,
  })) });
});

orderRoutes.get('/:orderId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const account = context.get('campusAccount');
  const order = await readOrder(
    databaseUrl,
    context.get('clerkUserId'),
    context.req.param('orderId'),
    account.role,
    account.supplier_id,
  );
  return order ? context.json({ order }) : context.json({ error: 'Order not found' }, 404);
});

orderRoutes.patch('/:orderId/status', async (context) => {
  const staff = isStaff(context);
  const administrator = isAdministrator(context);
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  let body: { status?: unknown; reason?: unknown; supplierId?: unknown; collected?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    // Validation below returns a clear 400 response.
  }
  const nextStatus = typeof body.status === 'string' ? body.status : '';
  const reason = typeof body.reason === 'string' ? body.reason.trim().slice(0, 500) : null;
  if (!isOrderStatus(nextStatus)) {
    return context.json({ error: 'Unknown order status' }, 400);
  }
  if (administrator && (!reason || reason.length < 3)) {
    return context.json({ error: 'Administrators must provide a reason for order changes' }, 400);
  }

  const orderId = context.req.param('orderId');
  const clerkUserId = context.get('clerkUserId');
  const account = context.get('campusAccount');
  const action = nextStatus === 'cancelled' ? 'cancel' : 'fulfill';
  if (!canPerformOrderAction(account.role, action, nextStatus) || (staff && action !== 'cancel')) {
    return context.json({error: 'This role cannot perform that action.'},403);
  }
  if (nextStatus === 'rejected' && (!reason || reason.length < 3)) {
    return context.json({error:'Enter a rejection reason of at least three characters.'},400);
  }
  const target = typeof body.supplierId === 'string' ? body.supplierId : null;
  const result = await queryDatabase<{outcome:string}>(databaseUrl,
    'SELECT campus_fulfill($1,$2,$3,$4,$5,$6,$7) AS outcome',
    [orderId,clerkUserId,target,nextStatus,reason,body.collected === true,crypto.randomUUID()]);
  switch (result.rows[0]?.outcome) {
    case 'ok': break;
    case 'missing': return context.json({error:'Assigned order not found.'},404);
    case 'forbidden': return context.json({error:'Access denied.'},403);
    case 'payment': return context.json({error:'Check payment before proceeding. Paid or online changes require administrator review.'},409);
    default: return context.json({error:'Order changed or action unavailable. Refresh and try again.'},409);
  }
  const push = sendOrderPush(context.env, orderId).catch(() => { console.warn('Optional order push failed; in-app inbox retained'); });
  try { context.executionCtx.waitUntil(push); } catch { await push; }
  return context.json({order: await readOrder(databaseUrl,clerkUserId,orderId,account.role,account.supplier_id)});
});

orderRoutes.post('/', requireCampusRole('staff'), async (context) => {
  // Kept as an explicit route guard because GET/PATCH support multiple roles.
  if (!isStaff(context)) return context.json({ error: 'Staff order access required' }, 403);
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  let body: { idempotencyKey?: unknown } = {};
  try {
    body = await context.req.json<{ idempotencyKey?: unknown }>();
  } catch {
    // Validation below returns the client-facing error.
  }
  const idempotencyKey = typeof body.idempotencyKey === 'string' ? body.idempotencyKey.trim() : '';
  if (!isValidIdempotencyKey(idempotencyKey)) {
    return context.json({ error: 'A valid idempotency key is required' }, 400);
  }

  const clerkUserId = context.get('clerkUserId');
  const orderId = crypto.randomUUID();
  const orderReference = `CK-${crypto.randomUUID().replaceAll('-', '').slice(0, 8).toUpperCase()}`;
  const placementEventId = crypto.randomUUID();
  const pickupSchedule = resolvePickupSchedule(new Date(), context.env);
  try {
    const rows = await neon(databaseUrl).query(
      'SELECT * FROM campus_place_order($1, $2, $3, $4, $5, $6, $7, $8)',
      [clerkUserId, idempotencyKey, orderId, orderReference, placementEventId,
        pickupSchedule.pickupLocation, pickupSchedule.pickupWindow, pickupSchedule.pickupDate],
    );
    if (rows[0]) return context.json({ order: orderResponse(rows[0] as never) });
    const cart = await queryDatabase<{ product_id: string; quantity: number; stock_quantity: number }>(
      databaseUrl,
      `SELECT ci.product_id, ci.quantity, p.stock_quantity
       FROM cart_items ci JOIN catalog_products p ON p.id = ci.product_id
       WHERE ci.clerk_user_id = $1`,
      [clerkUserId],
    );
    if (cart.rows.length === 0) return context.json({ error: 'Your basket is empty' }, 409);
    return context.json({ error: 'Basket prices or availability changed. Review your basket and try again.' }, 409);
  } catch (error) {
    const databaseError = error as { code?: string; message?: string };
    if (databaseError.code === '23505' || databaseError.message?.includes('orders_clerk_user_id_idempotency_key_key')) {
      const existing = await queryDatabase(databaseUrl,
        `SELECT id, order_reference, status, pickup_location, pickup_window, pickup_date::text AS pickup_date, total_minor, created_at
         FROM orders WHERE clerk_user_id = $1 AND idempotency_key = $2`,
        [clerkUserId, idempotencyKey]);
      if (existing.rows[0]) return context.json({ order: orderResponse(existing.rows[0] as never) });
    }
    throw error;
  }
});

export { orderRoutes };
