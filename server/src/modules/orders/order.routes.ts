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
import {
  canTransitionOrder,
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

function orderResponse(order: {
  id: string;
  order_reference: string;
  status: string;
  pickup_location: string;
  pickup_window: string;
  total_minor: number;
  created_at: string;
}) {
  return {
    id: order.id,
    orderReference: order.order_reference,
    status: order.status,
    pickupLocation: order.pickup_location,
    pickupWindow: order.pickup_window,
    totalMinor: order.total_minor,
    createdAt: order.created_at,
  };
}

async function readOrder(databaseUrl: string, clerkUserId: string, orderId: string, role: string, supplierId: string | null) {
  const result = await queryDatabase<{
    id: string;
    order_reference: string;
    status: string;
    pickup_location: string;
    pickup_window: string;
    total_minor: number;
    created_at: string;
    product_id: string;
    product_name: string;
    unit_price_minor: number;
    unit: string;
    quantity: number;
  }>(databaseUrl, `
    SELECT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window,
           o.total_minor, o.created_at, oi.product_id, oi.product_name,
           oi.unit_price_minor, oi.unit, oi.quantity
    FROM orders o
    LEFT JOIN order_items oi ON oi.order_id = o.id
    WHERE o.id = $1 AND (
      o.clerk_user_id = $2
      OR $3 = 'administrator'
      OR ($3 = 'supplier'
          AND $4 IS NOT NULL
          AND EXISTS (SELECT 1 FROM order_items assigned WHERE assigned.order_id = o.id AND assigned.supplier_id = $4)
          AND NOT EXISTS (SELECT 1 FROM order_items unassigned WHERE unassigned.order_id = o.id AND unassigned.supplier_id <> $4))
    )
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
    SELECT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window,
           o.total_minor, o.created_at
    FROM orders o
    WHERE o.clerk_user_id = $1
    ORDER BY o.created_at DESC
    LIMIT 50
  ` : isAdministrator(context) ? `
    SELECT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window,
           o.total_minor, o.created_at
    FROM orders o
    WHERE ($1 = '' OR o.status = $1)
      AND ($2 = '' OR EXISTS (
        SELECT 1 FROM order_items oi WHERE oi.order_id = o.id AND oi.supplier_id = $2
      ))
      AND ($3 = '' OR o.created_at >= $3::date)
      AND ($4 = '' OR o.created_at < ($4::date + INTERVAL '1 day'))
      AND ($5 = '' OR ($5 = 'cancelled' AND o.status = 'cancelled'))
    ORDER BY o.created_at DESC
    LIMIT 100
  ` : `
    SELECT DISTINCT o.id, o.order_reference, o.status, o.pickup_location, o.pickup_window,
           o.total_minor, o.created_at
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.id
    WHERE oi.supplier_id = $1
    ORDER BY o.created_at DESC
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
    `SELECT id, order_id, from_status, to_status, reason, created_at
     FROM order_status_events
     WHERE order_id = $1
     ORDER BY created_at DESC`,
    [orderId],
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
  const supplier = isSupplier(context);
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  let body: { status?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<{ status?: unknown; reason?: unknown }>();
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
  const existing = await queryDatabase<{ status: string }>(databaseUrl,
    administrator
      ? 'SELECT status FROM orders WHERE id = $1'
      : supplier
      ? `SELECT o.status FROM orders o
         WHERE o.id = $1 AND $2 IS NOT NULL
           AND EXISTS (SELECT 1 FROM order_items assigned WHERE assigned.order_id = o.id AND assigned.supplier_id = $2)
           AND NOT EXISTS (SELECT 1 FROM order_items other WHERE other.order_id = o.id AND other.supplier_id <> $2)`
      : 'SELECT status FROM orders WHERE id = $1 AND clerk_user_id = $2',
    administrator ? [orderId] : supplier ? [orderId, account.supplier_id] : [orderId, clerkUserId],
  );
  const currentStatus = existing.rows[0]?.status;
  if (!currentStatus) return context.json({ error: 'Order not found' }, 404);
  const role = account.role;
  const action = nextStatus === 'cancelled' ? 'cancel' : 'fulfill';
  if (!canPerformOrderAction(role, action, nextStatus)) {
    return context.json({ error: 'This account cannot perform that order transition' }, 403);
  }
  if (staff && nextStatus !== 'cancelled') {
    return context.json({ error: 'Staff can only cancel a placed order' }, 403);
  }
  if (supplier && !['preparing', 'ready'].includes(nextStatus)) {
    return context.json({ error: 'Suppliers can only advance assigned orders to preparing or ready' }, 403);
  }
  if (!canTransitionOrder(currentStatus, nextStatus)) {
    return context.json({ error: `Order cannot move from ${currentStatus} to ${nextStatus}` }, 409);
  }

  const sql = neon(databaseUrl);
  const eventId = crypto.randomUUID();
  const [transactionRows] = await sql.transaction((txn) => [txn.query(`
    WITH updated AS (
      UPDATE orders
      SET status = $3, updated_at = NOW()
      WHERE id = $1
        AND status = $2
        AND (
          $4 = 'administrator'
          OR ($4 = 'staff' AND clerk_user_id = $5)
          OR ($4 = 'supplier'
              AND $6 IS NOT NULL
              AND EXISTS (SELECT 1 FROM order_items assigned WHERE assigned.order_id = orders.id AND assigned.supplier_id = $6)
              AND NOT EXISTS (SELECT 1 FROM order_items other WHERE other.order_id = orders.id AND other.supplier_id <> $6))
        )
      RETURNING id, order_reference, clerk_user_id, status, pickup_location, pickup_window, total_minor, created_at
    ),
    event AS (
      INSERT INTO order_status_events (id, order_id, from_status, to_status, actor_clerk_user_id, reason)
      SELECT $7, id, $2, $3, $5, $8 FROM updated
    ),
    notification AS (
      INSERT INTO order_notifications (id, clerk_user_id, order_id, title, body)
      SELECT $9, clerk_user_id, id,
             CASE $3
               WHEN 'accepted' THEN 'Order accepted'
               WHEN 'preparing' THEN 'Order preparing'
               WHEN 'ready' THEN 'Order ready for pickup'
               WHEN 'completed' THEN 'Order completed'
               WHEN 'cancelled' THEN 'Order cancelled'
               ELSE 'Order updated'
             END,
             'Order ' || order_reference || ' is now ' || $3
      FROM updated
    ),
    restocked AS (
      UPDATE catalog_products p
      SET stock_quantity = p.stock_quantity + oi.quantity, updated_at = NOW()
      FROM order_items oi JOIN updated u ON u.id = oi.order_id
      WHERE p.id = oi.product_id AND u.status = 'cancelled'
    )
    SELECT * FROM updated
  `, [orderId, currentStatus, nextStatus, account.role, clerkUserId, account.supplier_id, eventId, reason, crypto.randomUUID()])]);
  const rows = transactionRows ?? [];
  if (!rows[0]) return context.json({ error: 'Order changed before this transition. Refresh and try again.' }, 409);
  return context.json({ order: orderResponse(rows[0] as never) });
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
  const sql = neon(databaseUrl);
  try {
    const [transactionRows] = await sql.transaction((txn) => [txn.query(`
      WITH existing AS (
        SELECT id, order_reference, status, pickup_location, pickup_window, total_minor, created_at
        FROM orders
        WHERE clerk_user_id = $1 AND idempotency_key = $2
      ),
      cart AS (
        SELECT ci.product_id, ci.quantity, p.name, p.supplier_id, p.price_minor, p.unit
        FROM cart_items ci
        JOIN catalog_products p ON p.id = ci.product_id
        WHERE ci.clerk_user_id = $1
      ),
      eligible AS (
        SELECT c.product_id
        FROM cart c
        JOIN catalog_products p ON p.id = c.product_id
        WHERE p.status = 'published'
          AND p.is_available = TRUE
          AND p.stock_quantity >= c.quantity
      ),
      ready AS (
        SELECT 1
        WHERE NOT EXISTS (SELECT 1 FROM existing)
          AND EXISTS (SELECT 1 FROM cart)
          AND (SELECT COUNT(*) FROM eligible) = (SELECT COUNT(*) FROM cart)
      ),
      updated AS (
        UPDATE catalog_products p
        SET stock_quantity = p.stock_quantity - c.quantity, updated_at = NOW()
        FROM cart c
        WHERE p.id = c.product_id
          AND EXISTS (SELECT 1 FROM ready)
        RETURNING p.id
      ),
      inserted AS (
        INSERT INTO orders (id, order_reference, clerk_user_id, status, pickup_location, pickup_window, total_minor, idempotency_key)
        SELECT $3, $4, $1, 'placed', $6, $7,
               SUM(c.price_minor * c.quantity), $2
        FROM cart c
        JOIN updated u ON u.id = c.product_id
        RETURNING id, order_reference, status, pickup_location, pickup_window, total_minor, created_at
      ),
      placed_event AS (
        INSERT INTO order_status_events (id, order_id, from_status, to_status, actor_clerk_user_id, reason)
        SELECT $5, id, NULL, 'placed', $1, 'Order placed by staff' FROM inserted
      ),
      payment AS (
        INSERT INTO payment_records (order_id, method, status)
        SELECT id, 'pay_at_pickup', 'pending' FROM inserted
      ),
      inserted_items AS (
        INSERT INTO order_items (order_id, product_id, product_name, supplier_id, unit_price_minor, unit, quantity)
        SELECT i.id, c.product_id, c.name, c.supplier_id, c.price_minor, c.unit, c.quantity
        FROM inserted i CROSS JOIN cart c
        RETURNING order_id
      ),
      cleared AS (
        DELETE FROM cart_items
        WHERE clerk_user_id = $1 AND EXISTS (SELECT 1 FROM inserted)
      )
      SELECT * FROM existing
      UNION ALL
      SELECT * FROM inserted
    `, [clerkUserId, idempotencyKey, orderId, orderReference, placementEventId,
      pickupSchedule.pickupLocation, pickupSchedule.pickupWindow])]);

    const rows = transactionRows ?? [];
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
        `SELECT id, order_reference, status, pickup_location, pickup_window, total_minor, created_at
         FROM orders WHERE clerk_user_id = $1 AND idempotency_key = $2`,
        [clerkUserId, idempotencyKey]);
      if (existing.rows[0]) return context.json({ order: orderResponse(existing.rows[0] as never) });
    }
    throw error;
  }
});

export { orderRoutes };
