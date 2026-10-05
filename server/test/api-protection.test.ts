import assert from 'node:assert/strict';
import test from 'node:test';
import { app } from '../src/app.js';

const protectedRoutes = [
  '/api/v1/me',
  '/api/v1/catalog/categories',
  '/api/v1/catalog/products',
  '/api/v1/cart',
  '/api/v1/orders',
  '/api/v1/supplier/products',
  '/api/v1/admin/accounts',
  '/api/v1/admin/suppliers',
  '/api/v1/admin/catalog/review',
  '/api/v1/admin/payments',
  '/api/v1/admin/audit',
  '/api/v1/notifications',
  '/api/v1/support',
  '/api/v1/admin/support',
] as const;

test('protected API routes stop before database access when authentication is unavailable', async () => {
  for (const path of protectedRoutes) {
    const response = await app.request(path);
    assert.equal(response.status, 503, path);
    assert.deepEqual(await response.json(), {
      error: 'Authentication is not configured',
    });
  }
});

test('health remains available without authentication configuration', async () => {
  const response = await app.request('/api/v1/health');

  assert.equal(response.status, 200);
  assert.equal((await response.json()).status, 'ok');
});
