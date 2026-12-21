import assert from 'node:assert/strict';
import test from 'node:test';
import { Hono } from 'hono';
import type { AppEnv } from '../src/types.js';
import {
  canAccessOrder,
  canPerformOrderAction,
  hasCampusRole,
  requireCampusRole,
} from '../src/modules/auth/authorization.middleware.js';
import { validateSupplierProductInput } from '../src/modules/supplier/product.validation.js';
import { catalogReviewTransition } from '../src/modules/admin/catalog.validation.js';
import { validateAccountChange } from '../src/modules/admin/account.validation.js';
import { validateSupplierCreate, validateSupplierStatusChange } from '../src/modules/admin/supplier.validation.js';
import { resolvePickupSchedule } from '../src/modules/orders/service.policy.js';
import { validateAuditQuery } from '../src/modules/admin/audit.validation.js';
import { app } from '../src/app.js';
import {
  cartSubtotalMinor,
  hasSufficientStock,
  validateCartQuantity,
} from '../src/modules/cart/cart.policy.js';
import {
  canTransitionOrder,
  isValidIdempotencyKey,
} from '../src/modules/orders/order.policy.js';

const account = (role: AppEnv['Variables']['campusAccount']['role']) => ({
  clerk_user_id: `${role}-user`,
  role,
  status: 'active' as const,
  display_name: `${role} user`,
  supplier_id: role === 'supplier' ? 'supplier-1' : null,
});

test('role policy only allows configured campus roles', () => {
  assert.equal(hasCampusRole(account('staff'), 'staff'), true);
  assert.equal(hasCampusRole(account('supplier'), 'staff'), false);
  assert.equal(hasCampusRole(account('administrator'), 'supplier'), false);
  assert.equal(hasCampusRole(account('administrator'), 'administrator'), true);
});

test('role middleware rejects a disallowed account before the handler', async () => {
  const app = new Hono<AppEnv>();
  app.use('*', async (context, next) => {
    context.set('campusAccount', account('supplier'));
    await next();
  });
  app.use('*', requireCampusRole('staff'));
  app.get('/', (context) => context.json({ reached: true }));

  const response = await app.request('/');
  assert.equal(response.status, 403);
  assert.deepEqual(await response.json(), {
    error: 'This account is not allowed to perform this action',
  });
});

test('role middleware allows an approved account to reach the handler', async () => {
  const app = new Hono<AppEnv>();
  app.use('*', async (context, next) => {
    context.set('campusAccount', account('staff'));
    await next();
  });
  app.use('*', requireCampusRole('staff'));
  app.get('/', (context) => context.json({ reached: true }));

  const response = await app.request('/');
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { reached: true });
});

test('order capabilities enforce role boundaries', () => {
  assert.equal(canPerformOrderAction('staff', 'place'), true);
  assert.equal(canPerformOrderAction('supplier', 'place'), false);
  assert.equal(canPerformOrderAction('staff', 'cancel'), true);
  assert.equal(canPerformOrderAction('supplier', 'cancel'), false);
  assert.equal(canPerformOrderAction('supplier', 'fulfill', 'preparing'), true);
  assert.equal(canPerformOrderAction('supplier', 'fulfill', 'completed'), true);
  assert.equal(canPerformOrderAction('administrator', 'fulfill', 'completed'), true);
});

test('order ownership prevents cross-staff access', () => {
  const base = {
    role: 'staff' as const,
    clerkUserId: 'staff-a',
    orderOwnerClerkUserId: 'staff-a',
    supplierId: null,
    itemSupplierIds: ['supplier-1'],
  };
  assert.equal(canAccessOrder(base), true);
  assert.equal(canAccessOrder({ ...base, clerkUserId: 'staff-b' }), false);
});

test('supplier access is scoped to their own portion of a mixed order', () => {
  const base = {
    role: 'supplier' as const,
    clerkUserId: 'supplier-user',
    orderOwnerClerkUserId: 'staff-a',
    supplierId: 'supplier-1',
    itemSupplierIds: ['supplier-1', 'supplier-1'],
  };
  assert.equal(canAccessOrder(base), true);
  assert.equal(canAccessOrder({ ...base, itemSupplierIds: ['supplier-1', 'supplier-2'] }), true);
  assert.equal(canAccessOrder({ ...base, itemSupplierIds: ['supplier-2'] }), false);
  assert.equal(canAccessOrder({ ...base, supplierId: null }), false);
});

test('administrator access is not limited by staff or supplier ownership', () => {
  assert.equal(canAccessOrder({
    role: 'administrator',
    clerkUserId: 'admin',
    orderOwnerClerkUserId: 'staff-a',
    supplierId: null,
    itemSupplierIds: [],
  }), true);
});

test('supplier product validation rejects invalid price and stock values', () => {
  assert.throws(() => validateSupplierProductInput({
    name: 'Tomatoes', categoryId: 'veg', priceMinor: -1, unit: 'kg', stockQuantity: 2,
  }, true), /priceMinor must be a non-negative integer/);
  assert.throws(() => validateSupplierProductInput({
    name: 'Tomatoes', categoryId: 'veg', priceMinor: 100, unit: 'kg', stockQuantity: 1.5,
  }, true), /stockQuantity must be a non-negative integer/);
});

test('supplier product validation requires the complete create payload', () => {
  assert.throws(() => validateSupplierProductInput({ name: 'Tomatoes' }, true), /required/);
  assert.deepEqual(validateSupplierProductInput({ stockQuantity: 4 }, false), { stockQuantity: 4 });
});

test('catalog review transitions enforce administrator workflow states', () => {
  assert.deepEqual(catalogReviewTransition('pending_review', 'approve'), {
    from: 'pending_review', to: 'published', isAvailable: true,
  });
  assert.deepEqual(catalogReviewTransition('pending_review', 'reject'), {
    from: 'pending_review', to: 'draft', isAvailable: false,
  });
  assert.deepEqual(catalogReviewTransition('published', 'pause'), {
    from: 'published', to: 'paused', isAvailable: false,
  });
  assert.deepEqual(catalogReviewTransition('paused', 'resume'), {
    from: 'paused', to: 'published', isAvailable: true,
  });
  assert.equal(catalogReviewTransition('draft', 'approve'), null);
  assert.equal(catalogReviewTransition('published', 'approve'), null);
});

test('account management validation requires a reason and valid role/status values', () => {
  assert.doesNotThrow(() => validateAccountChange({
    role: 'supplier', status: 'active', supplierId: 'supplier-1', reason: 'Roster approval',
  }));
  assert.throws(() => validateAccountChange({ role: 'owner', reason: 'x' }), /role must be/);
  assert.throws(() => validateAccountChange({ status: 'active' }), /reason/);
  assert.throws(() => validateAccountChange({ role: 'staff', supplierId: 12, reason: 'Fix access' }), /supplierId/);
});

test('supplier approval validation requires a verified organization payload and audited status change', () => {
  assert.deepEqual(validateSupplierCreate({
    name: 'Fresh Campus Supplies', contactName: 'Ravi', contactEmail: 'ravi@example.test', reason: 'Procurement review',
  }), {
    name: 'Fresh Campus Supplies', contactName: 'Ravi', contactEmail: 'ravi@example.test', reason: 'Procurement review',
  });
  assert.deepEqual(validateSupplierStatusChange({ status: 'active', reason: 'Documents verified' }), {
    status: 'active', reason: 'Documents verified',
  });
  assert.throws(() => validateSupplierCreate({ name: 'X', reason: 'ok' }), /Supplier name/);
  assert.throws(() => validateSupplierStatusChange({ status: 'deleted', reason: 'Remove' }), /status must be/);
});

test('service schedule moves orders after cutoff to the next working day', () => {
  const bindings = {
    SERVICE_TIME_ZONE: 'Asia/Kolkata',
    ORDER_CUTOFF_LOCAL: '13:00',
    PICKUP_LOCATION: 'Approved Counter',
    PICKUP_WINDOW: '13:00 - 13:30',
  };
  const afterCutoff = resolvePickupSchedule(new Date('2026-10-05T08:00:00.000Z'), bindings);
  assert.equal(afterCutoff.pickupLocation, 'Approved Counter');
  assert.equal(afterCutoff.scheduledForNextWorkingDay, true);
  const beforeCutoff = resolvePickupSchedule(new Date('2026-10-05T05:00:00.000Z'), bindings);
  assert.equal(beforeCutoff.scheduledForNextWorkingDay, false);
});

test('audit queries accept bounded filters and reject unsafe requests', () => {
  assert.deepEqual(validateAuditQuery({ source: 'catalog', query: 'price', limit: '25' }), {
    source: 'catalog', query: 'price', limit: 25,
  });
  assert.throws(() => validateAuditQuery({ source: 'payments' }), /Unknown audit source/);
  assert.throws(() => validateAuditQuery({ limit: '101' }), /between 1 and 100/);
  assert.throws(() => validateAuditQuery({ query: 'x'.repeat(81) }), /80 characters/);
});

test('liveness endpoint is cache-safe and does not require database credentials', async () => {
  const response = await app.request('http://localhost/api/v1/health');
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  const body = await response.json() as { status: string; service: string; checkedAt: string };
  assert.equal(body.status, 'ok');
  assert.equal(body.service, 'campuskart-api');
  assert.ok(Number.isFinite(Date.parse(body.checkedAt)));
});

test('cart policy calculates minor-unit totals and protects stock bounds', () => {
  assert.equal(cartSubtotalMinor([
    { priceMinor: 1250, quantity: 2 },
    { priceMinor: 99, quantity: 3 },
  ]), 2797);
  assert.equal(cartSubtotalMinor([]), 0);
  assert.equal(validateCartQuantity('4'), 4);
  assert.equal(validateCartQuantity(0), null);
  assert.equal(validateCartQuantity(1.5), null);
  assert.equal(validateCartQuantity(100), null);
  assert.equal(hasSufficientStock(5, 5), true);
  assert.equal(hasSufficientStock(6, 5), false);
});

test('order state and idempotency policies reject invalid transitions and keys', () => {
  assert.equal(canTransitionOrder('placed', 'accepted'), true);
  assert.equal(canTransitionOrder('placed', 'completed'), false);
  assert.equal(canTransitionOrder('completed', 'cancelled'), false);
  assert.equal(canTransitionOrder('unknown', 'placed'), false);
  assert.equal(isValidIdempotencyKey('1234567890abcdef'), true);
  assert.equal(isValidIdempotencyKey('too-short'), false);
  assert.equal(isValidIdempotencyKey('x'.repeat(129)), false);
});

test('pickup dates follow campus time, cutoff and weekend across calendar boundaries', () => {
  const settings = { SERVICE_TIME_ZONE: 'Asia/Kolkata', SERVICE_START_LOCAL: '09:00',
    SERVICE_END_LOCAL: '16:00', ORDER_CUTOFF_LOCAL: '13:00' };
  for (const [instant, expected] of [
    ['2026-12-18T07:29:59Z', '2026-12-18'],
    ['2026-12-18T07:30:00Z', '2026-12-21'],
    ['2026-12-19T06:30:00Z', '2026-12-21'],
    ['2026-12-20T06:30:00Z', '2026-12-21'],
    ['2026-12-31T09:30:00Z', '2027-01-01'],
    ['2026-12-21T03:30:00Z', '2026-12-21'],
  ] as const) {
    assert.equal(resolvePickupSchedule(new Date(instant), settings).pickupDate, expected);
  }
});
