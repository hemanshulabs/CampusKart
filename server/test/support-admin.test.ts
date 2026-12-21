import assert from 'node:assert/strict';
import test from 'node:test';
import { createSupportAdminRoutes } from '../src/modules/support/support.routes.js';
import type { queryDatabase } from '../src/db/pool.js';
import type { CampusRole } from '../src/modules/auth/account.middleware.js';
import { app } from '../src/app.js';

function fixture(role: CampusRole) {
  const writes: unknown[][] = [];
  const query: typeof queryDatabase = async <T>(_url: string, sql: string, args: unknown[] = []) => {
    if (sql.includes('UPDATE support_requests')) {
      writes.push(args);
      if (writes.length > 1) return { rows: [] };
    }
    return { rows: [{ reference: 'SUP-001', order_reference: 'CK-1', status: writes.length ? 'resolved' : 'open',
      resolution: args[1], clerk_user_id: 'private' }] as T[] };
  };
  const routes = createSupportAdminRoutes({
    query,
    authenticate: async (c, next) => { c.set('clerkUserId', 'actor'); await next(); },
    authorize: async (c, next) => {
      c.set('campusAccount', { clerk_user_id: 'actor', role, status: 'active', supplier_id: null, display_name: null });
      await next();
    },
  });
  const env = { DATABASE_URL: 'fixture' };
  return {
    writes,
    list: () => routes.request('/', {}, env),
    resolve: (resolution: unknown) => routes.request('/SUP-001/resolve', {
      method: 'PATCH', body: JSON.stringify({ resolution, actor: 'spoofed' }),
      headers: { 'Content-Type': 'application/json' },
    }, env),
  };
}

test('support changes require an authenticated administrator', async () => {
  assert.equal((await app.request('/api/v1/admin/support/SUP-001/resolve', { method: 'PATCH' })).status, 503);
  for (const role of ['staff', 'supplier'] as const) {
    const f = fixture(role);
    assert.equal((await f.list()).status, 403);
    assert.equal((await f.resolve('Replaced item')).status, 403);
    assert.equal(f.writes.length, 0);
  }
});

test('resolution validates input, uses session actor, and handles an already closed request', async () => {
  const f = fixture('administrator');
  assert.equal((await f.list()).status, 200);
  for (const note of [null, false, '    ', 'a'.repeat(1001), 'abc\0def']) {
    assert.equal((await f.resolve(note)).status, 400);
  }
  assert.equal(f.writes.length, 0);
  const result = await f.resolve('  Replaced item  ');
  assert.equal(result.status, 200);
  const { request } = await result.json();
  assert.equal(request.resolution, 'Replaced item');
  assert.equal(request.status, 'resolved');
  assert.equal(request.clerkUserId, undefined);
  assert.deepEqual(f.writes[0]?.slice(0, 2), ['SUP-001', 'Replaced item']);
  assert.equal(f.writes[0]?.[3], 'actor');
  assert.equal((await f.resolve('Another update')).status, 409);
});
