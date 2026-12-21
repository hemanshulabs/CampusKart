import assert from 'node:assert/strict';
import test from 'node:test';
import { createHmac } from 'node:crypto';
import { Hono } from 'hono';
import { app } from '../src/app.js';
import { createPaymentRoutes, createPaymentWebhookRoutes, recordProviderPayment } from '../src/modules/payments/payment.routes.js';
import { assertCaptured, paymentConfiguration, razorpayRequest, validSignature, type ProviderPayment } from '../src/modules/payments/razorpay.js';
import type { AppEnv } from '../src/types.js';
import type { queryDatabase } from '../src/db/pool.js';
import { validateAuditQuery } from '../src/modules/admin/audit.validation.js';

const env = { DATABASE_URL: 'test', RAZORPAY_KEY_ID: 'rzp_test_fixture', RAZORPAY_KEY_SECRET: 'fixture-secret' };

test('Worker checkout uses manual redirects and rejects a redirected provider response', async () => {
  let redirect: RequestRedirect | undefined;
  await assert.rejects(razorpayRequest(env, 'orders', { amount: 12500 }, async (_, init) => {
    redirect = init?.redirect;
    return Response.redirect('https://example.invalid/', 307);
  }), /could not confirm/);
  assert.equal(redirect, 'manual');
});
const payment: ProviderPayment = { id: 'pay_fixture', order_id: 'order_fixture', amount: 12500, currency: 'INR', status: 'captured', captured: true };

test('signature verification rejects tampering and malformed signatures', async () => {
  assert.equal(validateAuditQuery({ source: 'payment' }).source, 'payment');
  const signature = createHmac('sha256', env.RAZORPAY_KEY_SECRET).update('order_fixture|pay_fixture').digest('hex');
  assert.equal(await validSignature('order_fixture|pay_fixture', signature, env.RAZORPAY_KEY_SECRET), true);
  assert.equal(await validSignature('other|pay_fixture', signature, env.RAZORPAY_KEY_SECRET), false);
  assert.equal(await validSignature('order_fixture|pay_fixture', 'invalid', env.RAZORPAY_KEY_SECRET), false);
});
test('only test keys are allowed; captured amount/currency/order must match', () => {
  assert.throws(() => paymentConfiguration({ RAZORPAY_KEY_ID: 'rzp_live_notallowed', RAZORPAY_KEY_SECRET: 'secret' }));
  assert.throws(() => paymentConfiguration({}));
  assert.doesNotThrow(() => assertCaptured(payment, 'order_fixture', 12500));
  for (const change of [{ amount: 100 }, { currency: 'USD' }, { order_id: 'order_other' }, { status: 'authorized' }, { captured: false }, { amount_refunded: 100 }]) {
    assert.throws(() => assertCaptured({ ...payment, ...change }, 'order_fixture', 12500));
  }
});

function fixture(options: { attempts?: ProviderPayment[]; orderStatus?: string; started?: boolean; missing?: boolean; role?: 'staff' | 'supplier' | 'administrator'; claimed?: boolean; providerId?: string; provider?: ProviderPayment; providerFailure?: boolean } = {}) {
  const calls: Array<{ sql: string; params: unknown[] }> = [];
  const row = { order_id: 'campus-order', total_minor: 12500, order_status: options.orderStatus ?? 'placed', started: options.started ?? false, method: options.providerId ? 'razorpay' : 'pay_at_pickup', status: 'pending', provider_order_id: options.providerId ?? null, provider_payment_id: null, reference: null };
  const query: typeof queryDatabase = async <T>(_db: string, sql: string, params: unknown[] = []) => {
    calls.push({ sql, params });
    if (sql.includes('FROM orders o LEFT JOIN')) return { rows: (options.missing ? [] : [row]) as T[] };
    if (sql.includes('campus_claim_online_payment')) return { rows: (options.claimed === false ? [] : [{ order_id: row.order_id }]) as T[] };
    if (sql.includes('SET provider_order_id')) row.provider_order_id = params[1] as string;
    if (sql.includes("SET status = 'failed'")) row.status = 'failed';
    if (sql.includes('provider_payment_events')) { row.status = params[2] as string; row.method = 'razorpay'; }
    return { rows: [{ order_id: row.order_id }] as T[] };
  };
  let providerCalls = 0;
  const request: typeof fetch = async (_url, init) => {
    providerCalls++;
    if (options.providerFailure) return new Response('{}', { status: 503 });
    if (init?.body) {
      const sent = JSON.parse(init.body as string);
      assert.equal(sent.amount, 12500);
      assert.equal(sent.partial_payment, false);
      return Response.json({ id: 'order_fixture', amount: 12500, currency: 'INR' });
    }
    if (String(_url).endsWith('/payments')) return Response.json({ items: options.attempts ?? [] });
    return Response.json(options.provider ?? payment);
  };
  const routes = new Hono<AppEnv>();
  routes.route('/payments', createPaymentRoutes({ query, request,
    authenticate: async (c, next) => { c.set('clerkUserId', 'staff-fixture'); await next(); },
    authorize: async (c, next) => { c.set('campusAccount', { clerk_user_id: 'staff-fixture', role: options.role ?? 'staff', status: 'active', display_name: null, supplier_id: null }); await next(); },
  }));
  const call = (path: string, body: unknown = {}) => routes.request(`/payments/campus-order/${path}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) }, env);
  const webhook = createPaymentWebhookRoutes({ query, request });
  const deliver = (raw: string, signed = raw) => webhook.request('/', {
    method: 'POST', body: raw, headers: {
      'X-Razorpay-Signature': createHmac('sha256', 'fixture-webhook').update(signed).digest('hex'),
    },
  }, { ...env, RAZORPAY_WEBHOOK_SECRET: 'fixture-webhook' });
  return { call, calls, deliver, providerCalls: () => providerCalls };
}

test('checkout uses database amount and session owner, not client amount/user', async () => {
  const f = fixture();
  const response = await f.call('checkout', { amount: 1, clerkUserId: 'attacker' });
  assert.equal(response.status, 200);
  assert.equal((await response.json()).checkout.amountMinor, 12500);
  assert.equal(f.calls[0]!.params[1], 'staff-fixture');
  assert.equal(f.providerCalls(), 1);
});
test('checkout reuses saved provider order and denies overlapping claims', async () => {
  const existing = fixture({ providerId: 'order_fixture' });
  assert.equal((await existing.call('checkout')).status, 200);
  assert.equal(existing.providerCalls(), 1); // Read existing attempts without creating another order.
  assert.equal(existing.calls.some((c) => c.sql.includes('campus_claim_online_payment')), false);
  const busy = fixture({ claimed: false });
  assert.equal((await busy.call('checkout')).status, 409);
  assert.equal(busy.providerCalls(), 0);
});
test('foreign order and wrong campus roles never reach the provider', async () => {
  for (const options of [{ missing: true }, { role: 'supplier' as const }, { role: 'administrator' as const }]) {
    const f = fixture(options);
    assert.ok([403, 404].includes((await f.call('checkout')).status));
    assert.equal(f.providerCalls(), 0);
  }
});
test('provider failure cannot return a checkout or mark a payment paid', async () => {
  const f = fixture({ providerFailure: true });
  assert.equal((await f.call('checkout')).status, 502);
  const release = f.calls.find((c) => c.sql.includes("SET method = 'pay_at_pickup'"));
  assert.ok(release);
  assert.equal(release.params[1], f.calls[1]!.params[2]);
  assert.equal(f.calls.some((call) => call.sql.includes('provider_payment_events')), false);
});
test('successful callback needs signature AND captured provider status', async () => {
  const signature = createHmac('sha256', env.RAZORPAY_KEY_SECRET).update('order_fixture|pay_fixture').digest('hex');
  const good = fixture({ providerId: 'order_fixture' });
  assert.equal((await good.call('verify', { paymentId: payment.id, signature })).status, 200);
  assert.ok(good.calls.some((call) => call.sql.includes('provider_payment_events')));
  const wrong = fixture({ providerId: 'order_fixture' });
  assert.equal((await wrong.call('verify', { paymentId: payment.id, signature: '0'.repeat(64) })).status, 400);
  assert.equal(wrong.providerCalls(), 0);
  const pending = fixture({ providerId: 'order_fixture', provider: { ...payment, status: 'authorized', captured: false } });
  assert.equal((await pending.call('verify', { paymentId: payment.id, signature })).status, 409);
  assert.equal(pending.calls.some((call) => call.sql.includes('provider_payment_events')), false);
});
test('full refunds are provider-owned and repeat delivery is idempotent in SQL', async () => {
  const statements: string[] = [];
  const query: typeof queryDatabase = async <T>(_db: string, sql: string) => { statements.push(sql); return { rows: [{ order_id: 'campus-order' }] as T[] }; };
  await recordProviderPayment('test', { ...payment, status: 'refunded', amount_refunded: payment.amount }, query);
  assert.match(statements[0]!, /ON CONFLICT \(payment_id, status\) DO NOTHING/);
  assert.match(statements[0]!, /CASE WHEN p.status = 'refunded' THEN 'refunded'/);
  await assert.rejects(() => recordProviderPayment('test', { ...payment, status: 'refunded', amount_refunded: 100 }, query));
});
test('production payment endpoints remain protected and unsigned webhooks rejected', async () => {
  for (const path of ['payments/order', 'payments/order/checkout', 'payments/order/verify', 'payments/order/sync']) {
    const response = await app.request(`/api/v1/${path}`, { method: path.endsWith('/order') ? 'GET' : 'POST' });
    assert.ok([401, 503].includes(response.status));
  }
  const response = await app.request('/api/v1/webhooks/razorpay', { method: 'POST', body: '{}' }, { DATABASE_URL: 'test', RAZORPAY_WEBHOOK_SECRET: 'fixture-secret' });
  assert.equal(response.status, 400);
});

const refund = { ...payment, status: 'refunded', amount_refunded: payment.amount };
const failed = { ...payment, id: 'pay_failed', status: 'failed', captured: false };
const captureEvent = JSON.stringify({ event: 'payment.captured', payload: { payment: { entity: { id: payment.id } } } });
const refundEvent = JSON.stringify({ event: 'refund.processed', payload: { refund: { entity: { payment_id: payment.id } } } });

test('restart recovery checks the saved order and handles retries, capture and full refund', async () => {
  for (const [attempts, expected] of [
    [[failed], 'failed'], [[failed, payment], 'paid'], [[refund], 'refunded'],
  ] as const) {
    const f = fixture({ providerId: payment.order_id, attempts: [...attempts] });
    const response = await f.call('sync');
    assert.equal(response.status, 200);
    assert.equal((await response.json()).payment.status, expected);
    assert.equal((await f.call('checkout')).status, expected === 'failed' ? 200 : 409);
  }
});

test('a pending authorization, cancelled order or late capture blocks a fresh checkout', async () => {
  const pending = fixture({ providerId: payment.order_id, attempts: [failed, { ...payment, captured: false, status: 'authorized' }] });
  assert.equal((await (await pending.call('sync')).json()).payment.awaitingCapture, true);
  assert.equal((await pending.call('checkout')).status, 409);
  const cancelled = fixture({ orderStatus: 'cancelled' });
  assert.equal((await cancelled.call('checkout')).status, 409);
  assert.equal(cancelled.providerCalls(), 0);
  const captured = fixture({ providerId: payment.order_id, attempts: [payment] });
  assert.equal((await captured.call('checkout')).status, 409);
});

test('sync rejects attempts for another order, wrong amount and partial refunds', async () => {
  for (const change of [{ order_id: 'order_other' }, { amount: 100 }, { amount_refunded: 500 }]) {
    const f = fixture({ providerId: payment.order_id, attempts: [{ ...payment, ...change }] });
    assert.ok((await f.call('sync')).status >= 400);
    assert.equal(f.calls.some((c) => c.sql.includes('provider_payment_events')), false);
  }
});

test('signed capture and full-refund webhooks verify the provider before writing', async () => {
  for (const [body, provider, status] of [[captureEvent, payment, 'paid'], [refundEvent, refund, 'refunded']] as const) {
    const f = fixture({ provider });
    assert.equal((await f.deliver(body + ' ', body)).status, 400);
    assert.equal(f.providerCalls(), 0);
    assert.equal((await f.deliver(body)).status, 200);
    assert.equal(f.calls[0]!.params[2], status);
    assert.equal((await f.deliver(body)).status, 200);
  }
});

test('webhooks reject malformed bodies, mismatched receipts and unconfirmed refunds', async () => {
  const invalid = fixture();
  assert.equal((await invalid.deliver('null')).status, 400);
  assert.equal((await invalid.deliver('{')).status, 400);
  assert.equal((await invalid.deliver(refundEvent)).status, 503);
  assert.equal(invalid.calls.length, 0);
  const wrong = fixture({ provider: { ...payment, id: 'pay_other' } });
  assert.equal((await wrong.deliver(captureEvent)).status, 503);
  assert.equal(wrong.calls.length, 0);
  const liveEvent = JSON.stringify({ event: 'payment.captured', payload: { payment: { entity: { id: payment.id, livemode: true } } } });
  const live = fixture({ provider: payment });
  assert.equal((await live.deliver(liveEvent)).status, 400);
  assert.equal(live.providerCalls(), 0);
});

test('sync exposes providerConfigured even after fulfillment starts while blocking new checkout', async () => {
  const f = fixture({ providerId: payment.order_id, started: true, attempts: [refund] });
  const syncResponse = await f.call('sync');
  assert.equal(syncResponse.status, 200);
  const synced = (await syncResponse.json()).payment;
  assert.equal(synced.providerConfigured, true);
  assert.equal(synced.onlineEnabled, false);
  assert.equal(synced.status, 'refunded');
  const retry = fixture({ providerId: payment.order_id, started: true });
  assert.equal((await retry.call('checkout')).status, 409);
  assert.equal(retry.providerCalls(), 0);
});
