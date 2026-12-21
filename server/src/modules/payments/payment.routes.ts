import { Hono, type MiddlewareHandler } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import { runtimeValue, type AppEnv, type RuntimeBindings } from '../../types.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { PaymentError, assertCaptured, paymentConfiguration, razorpayRequest, validSignature, type ProviderPayment } from './razorpay.js';

type RecordRow = { collected_minor?:number; started?:boolean; order_id: string; total_minor: number; order_status: string; method: string; status: string; provider_order_id: string | null; provider_payment_id: string | null; reference: string | null };
type Dependencies = { query?: typeof queryDatabase; authenticate?: MiddlewareHandler<AppEnv>; authorize?: MiddlewareHandler<AppEnv>; request?: typeof fetch };
const view = (row: RecordRow, enabled: boolean) => ({ orderStatus: row.order_status, method: row.method, status: row.status, reference: row.reference, providerConfigured: enabled, onlineEnabled: enabled && !row.started, totalMinor: row.total_minor, collectedMinor:row.collected_minor??0 });

export function createPaymentRoutes(deps: Dependencies = {}) {
  const query = deps.query ?? queryDatabase;
  const routes = new Hono<AppEnv>();
  routes.use('*', deps.authenticate ?? requireClerkSession);
  routes.use('*', deps.authorize ?? requireActiveCampusAccount);
  routes.use('*', requireCampusRole('staff'));
  routes.use('*', async (c, next) => {
    c.header('Cache-Control', 'no-store');
    await next();
  });
  routes.onError((error, context) => {
    if (error instanceof PaymentError) return context.json({ error: error.message }, error.status);
    console.error('Payment database operation failed');
    return context.json({ error: 'Payment status unavailable. Refresh before retrying.' }, 503);
  });

  async function read(database: string, userId: string, orderId: string) {
    const result = await query<RecordRow>(database, `SELECT o.id AS order_id, o.total_minor, o.status AS order_status,
      COALESCE(p.method, 'pay_at_pickup') AS method, COALESCE(p.status, 'pending') AS status,
      p.provider_order_id, p.provider_payment_id, p.reference,
      (SELECT coalesce(sum(f.collected_minor),0)::int FROM order_fulfillments f WHERE f.order_id=o.id) AS collected_minor,
      EXISTS (SELECT 1 FROM order_fulfillments f WHERE f.order_id=o.id AND f.status<>'placed') AS started
      FROM orders o LEFT JOIN payment_records p ON p.order_id = o.id
      WHERE o.id = $1 AND o.clerk_user_id = $2`, [orderId, userId]);
    return result.rows[0];
  }

  // Re-read all attempts before offering another checkout. A failed attempt
  // must never mask a later capture, refund or pending authorization.
  async function reconcile(env: RuntimeBindings, database: string, row: RecordRow) {
    const id = row.provider_order_id;
    if (!id || row.status === 'refunded') return false;
    if (!/^order_[A-Za-z0-9]+$/.test(id)) throw new PaymentError('Invalid saved payment order.', 409);
    const result = await razorpayRequest<{ items: ProviderPayment[] }>(
      env, `orders/${id}/payments`, undefined, deps.request,
    );
    if (!Array.isArray(result.items) || result.items.some((p) =>
      !p || p.order_id !== id || p.amount !== row.total_minor || p.currency !== 'INR' ||
      !/^pay_[A-Za-z0-9]+$/.test(p.id))) {
      throw new PaymentError('Provider attempts do not match this order.');
    }
    const settled = result.items.filter((p) => p.status === 'captured' || p.status === 'refunded');
    if (settled.length > 1) throw new PaymentError('Multiple settled attempts require administrator review.', 409);
    if (settled[0]) {
      await recordProviderPayment(database, settled[0], query);
      return false;
    }
    if (result.items.some((p) => p.status !== 'failed')) return true;
    if (result.items.length) {
      await query(database, `UPDATE payment_records SET status = 'failed', updated_at = NOW()
        WHERE order_id = $1 AND method = 'razorpay' AND provider_order_id = $2
          AND provider_payment_id IS NULL AND status = 'pending'`, [row.order_id, id]);
    }
    return false;
  }

  routes.get('/:orderId', async (c) => {
    const database = runtimeValue(c.env, 'DATABASE_URL');
    if (!database) throw new PaymentError('Database is not configured', 503);
    const row = await read(database, c.get('clerkUserId'), c.req.param('orderId'));
    if (!row) return c.json({ error: 'Order not found' }, 404);
    let enabled = false;
    try { paymentConfiguration(c.env); enabled = true; } catch { /* optional integration */ }
    return c.json({ payment: view(row, enabled) });
  });

  routes.post('/:orderId/checkout', async (c) => {
    const { keyId } = paymentConfiguration(c.env);
    const database = runtimeValue(c.env, 'DATABASE_URL');
    if (!database) throw new PaymentError('Database is not configured', 503);
    const row = await read(database, c.get('clerkUserId'), c.req.param('orderId'));
    if (!row) return c.json({ error: 'Order not found' }, 404);
    if (row.order_status !== 'placed' || row.started || !['pending', 'failed'].includes(row.status)) throw new PaymentError('This order is no longer eligible for online payment.', 409);
    if (row.total_minor < 100) throw new PaymentError('Online payment requires an order of at least one rupee.', 400);
    const checkout = (providerOrderId: string) => ({ keyId, providerOrderId, amountMinor: row.total_minor, currency: 'INR' });
    if (row.provider_order_id) {
      const pending = await reconcile(c.env, database, row);
      const current = await read(database, c.get('clerkUserId'), row.order_id);
      if (pending || !current || current.order_status !== 'placed' ||
          current.provider_order_id !== row.provider_order_id || !['pending', 'failed'].includes(current.status)) {
        throw new PaymentError('Checkout is no longer available. Refresh payment status before retrying.', 409);
      }
      return c.json({ checkout: checkout(row.provider_order_id) });
    }
    const lease = crypto.randomUUID();
    // Reserve the ledger atomically so overlapping checkout requests cannot
    // expose different payable provider orders for one campus order.
    const claimed = await query<{ order_id: string }>(database,
      'SELECT * FROM campus_claim_online_payment($1, $2, $3)', [row.order_id, c.get('clerkUserId'), lease]);
    if (!claimed.rows[0]) throw new PaymentError('Another checkout is starting. Wait a minute and refresh.', 409);
    let provider: { id: string; amount: number; currency: string };
    try {
      provider = await razorpayRequest<{ id: string; amount: number; currency: string }>(c.env, 'orders', {
        amount: row.total_minor, currency: 'INR', receipt: row.order_id.slice(0, 40), partial_payment: false,
      }, deps.request);
      if (!/^order_[a-zA-Z0-9]+$/.test(provider.id) || provider.amount !== row.total_minor || provider.currency !== 'INR') throw new PaymentError('Provider returned an unexpected order.');
    } catch (error) {
      // No payable provider order has been exposed. Release only our own lease.
      await query(database, `UPDATE payment_records SET method = 'pay_at_pickup',
        initiation_token = NULL, initiation_started_at = NULL, updated_at = NOW()
        WHERE order_id = $1 AND initiation_token = $2 AND provider_order_id IS NULL
          AND status IN ('pending', 'failed')`, [row.order_id, lease]);
      throw error;
    }
    const saved = await query(database, `UPDATE payment_records SET provider_order_id = $2, initiation_token = NULL, initiation_started_at = NULL, updated_at = NOW()
      WHERE order_id = $1 AND initiation_token = $3 AND provider_order_id IS NULL
        AND EXISTS (SELECT 1 FROM orders WHERE id = $1 AND status = 'placed') RETURNING order_id`, [row.order_id, provider.id, lease]);
    if (!saved.rows[0]) throw new PaymentError('Checkout changed. Refresh before retrying.', 409);
    return c.json({ checkout: checkout(provider.id) });
  });

  routes.post('/:orderId/verify', async (c) => {
    const { secret } = paymentConfiguration(c.env);
    const database = runtimeValue(c.env, 'DATABASE_URL');
    if (!database) throw new PaymentError('Database is not configured', 503);
    const row = await read(database, c.get('clerkUserId'), c.req.param('orderId'));
    if (!row) return c.json({ error: 'Order not found' }, 404);
    const body = await c.req.json().catch(() => null) as { paymentId?: unknown; signature?: unknown } | null;
    if (!row.provider_order_id || typeof body?.paymentId !== 'string' || !/^pay_[a-zA-Z0-9]+$/.test(body.paymentId) || typeof body.signature !== 'string') throw new PaymentError('Invalid payment verification request.', 400);
    if (!await validSignature(`${row.provider_order_id}|${body.paymentId}`, body.signature, secret)) throw new PaymentError('Payment signature could not be verified.', 400);
    const payment = await razorpayRequest<ProviderPayment>(c.env, `payments/${body.paymentId}`, undefined, deps.request);
    if (payment.id !== body.paymentId) throw new PaymentError('Provider payment does not match the signed receipt.', 400);
    assertCaptured(payment, row.provider_order_id, row.total_minor);
    await recordProviderPayment(database, payment, query);
    const updated = await read(database, c.get('clerkUserId'), row.order_id);
    return c.json({ payment: view(updated!, true) });
  });

  // Recovery for lost app callbacks/restarts; never trusts client payment state.
  routes.post('/:orderId/sync', async (c) => {
    const database = runtimeValue(c.env, 'DATABASE_URL');
    if (!database) throw new PaymentError('Database is not configured', 503);
    const row = await read(database, c.get('clerkUserId'), c.req.param('orderId'));
    if (!row) return c.json({ error: 'Order not found' }, 404);
    const awaitingCapture = await reconcile(c.env, database, row);
    const updated = await read(database, c.get('clerkUserId'), row.order_id);
    if (!updated) return c.json({ error: 'Order not found' }, 404);
    let enabled = false;
    try { paymentConfiguration(c.env); enabled = true; } catch { /* optional integration */ }
    return c.json({ payment: { ...view(updated, enabled), awaitingCapture } });
  });
  return routes;
}

export async function recordProviderPayment(database: string, payment: ProviderPayment, query: typeof queryDatabase = queryDatabase) {
  if (!/^order_[A-Za-z0-9]+$/.test(payment.order_id) || payment.currency !== 'INR' || !Number.isSafeInteger(payment.amount) || payment.amount < 100 || !/^pay_[a-zA-Z0-9]+$/.test(payment.id)) throw new PaymentError('Invalid provider payment.', 400);
  const refunded = payment.status === 'refunded' && payment.amount_refunded === payment.amount;
  if (!refunded && (payment.status !== 'captured' || payment.captured !== true || (payment.amount_refunded ?? 0) !== 0)) throw new PaymentError('Payment is not captured or fully refunded.', 409);
  const result = await query(database, `WITH updated AS (
    UPDATE payment_records p SET status = CASE WHEN p.status = 'refunded' THEN 'refunded' ELSE $3 END, provider_payment_id = $2, reference = $2,
      updated_at = CASE WHEN p.status IN ('refunded', $3) THEN p.updated_at ELSE NOW() END
    FROM orders o WHERE p.order_id = o.id AND p.method = 'razorpay' AND p.provider_order_id = $1
      AND o.total_minor = $4 AND (p.provider_payment_id IS NULL OR p.provider_payment_id = $2)
    RETURNING p.order_id, p.status
  ), audit AS (
    INSERT INTO provider_payment_events (payment_id, status, order_id)
    SELECT $2, status, order_id FROM updated ON CONFLICT (payment_id, status) DO NOTHING
  ) SELECT order_id FROM updated`, [payment.order_id, payment.id, refunded ? 'refunded' : 'paid', payment.amount]);
  if (!result.rows[0]) throw new PaymentError('Payment ledger does not match this provider payment.', 409);
}

export const paymentRoutes = createPaymentRoutes();
export function createPaymentWebhookRoutes(deps: Pick<Dependencies, 'query' | 'request'> = {}) {
  const paymentWebhookRoutes = new Hono<AppEnv>();
  paymentWebhookRoutes.post('/', async (c) => {
    const secret = runtimeValue(c.env, 'RAZORPAY_WEBHOOK_SECRET');
    const database = runtimeValue(c.env, 'DATABASE_URL');
    if (!secret?.trim() || !database) return c.json({ error: 'Webhook is not configured' }, 503);
    const raw = await c.req.text();
    if (!await validSignature(raw, c.req.header('X-Razorpay-Signature') ?? '', secret)) return c.json({ error: 'Invalid webhook signature' }, 400);
    let event: { event?: string; payload?: { payment?: { entity?: { id?: string; livemode?: boolean } }; refund?: { entity?: { payment_id?: string; livemode?: boolean } } } };
    try { event = JSON.parse(raw); } catch { return c.json({ error: 'Invalid webhook body' }, 400); }
    if (!event || typeof event !== 'object') return c.json({ error: 'Invalid webhook body' }, 400);
    if (!['payment.captured', 'refund.processed'].includes(event.event ?? '')) return c.json({ received: true });
    // This college demo strictly accepts test-mode events only.
    if (event.payload?.payment?.entity?.livemode === true || event.payload?.refund?.entity?.livemode === true) {
      return c.json({ error: 'Only test-mode payment webhooks are accepted.' }, 400);
    }
    // refund.processed carries a refund entity rather than a payment entity.
    const id = event.event === 'refund.processed' ? event.payload?.refund?.entity?.payment_id : event.payload?.payment?.entity?.id;
    if (typeof id !== 'string' || !/^pay_[a-zA-Z0-9]+$/.test(id)) return c.json({ error: 'Missing provider payment' }, 400);
    try {
      const payment = await razorpayRequest<ProviderPayment>(c.env, `payments/${id}`, undefined, deps.request);
      if (payment.id !== id || (event.event === 'refund.processed' && payment.status !== 'refunded')) {
        return c.json({ error: 'Payment update is not confirmed yet.' }, 503);
      }
      await recordProviderPayment(database, payment, deps.query);
      return c.json({ received: true });
    } catch { return c.json({ error: 'Payment not recorded. Provider should retry.' }, 503); }
  });
  return paymentWebhookRoutes;
}

export const paymentWebhookRoutes = createPaymentWebhookRoutes();
