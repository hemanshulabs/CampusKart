import assert from 'node:assert/strict';
import test from 'node:test';
import { Hono } from 'hono';
import { createRegistrationRoutes } from '../src/modules/auth/registration.routes.js';
import { validateRegistration, verifiedPrimaryEmail } from '../src/modules/auth/registration.validation.js';
import type { AppEnv } from '../src/types.js';
import type { queryDatabase } from '../src/db/pool.js';
import { app as productionApp } from '../src/app.js';

test('production registration endpoints require real Clerk authentication', async () => {
  for (const method of ['GET', 'POST']) {
    const response = await productionApp.request('/api/v1/registration', { method });
    assert.ok(response.status === 401 || response.status === 503);
  }
});

test('registration accepts only staff/supplier and rejects privilege fields', () => {
  assert.deepEqual(validateRegistration({ role: 'staff', displayName: ' Staff Name ' }), { role: 'staff', displayName: 'Staff Name', organizationName: null });
  assert.deepEqual(validateRegistration({ role: 'supplier', displayName: 'Contact', organizationName: ' Store ' }), { role: 'supplier', displayName: 'Contact', organizationName: 'Store' });
  for (const body of [null, [], { role: 'administrator', displayName: 'Admin' },
    { role: 'staff', displayName: 'Name', status: 'active' }, { role: 'staff', displayName: 'Name', clerkUserId: 'another-user' },
    { role: 'supplier', displayName: 'Name' }, { role: 'staff', displayName: 'x' },
    { role: 'staff', displayName: 'Name', organizationName: 'Store' }]) {
    assert.throws(() => validateRegistration(body));
  }
});
test('only the verified primary Clerk email qualifies', () => {
  const user = { primaryEmailAddressId: 'primary', emailAddresses: [
    { id: 'primary', emailAddress: 'staff@example.test', verification: { status: 'unverified' } },
    { id: 'secondary', emailAddress: 'other@example.test', verification: { status: 'verified' } },
  ] };
  assert.equal(verifiedPrimaryEmail(user), null);
  user.emailAddresses[0]!.verification.status = 'verified';
  assert.equal(verifiedPrimaryEmail(user), 'staff@example.test');
});

function fixture(options: { email?: string | null; existing?: string; emailFailure?: boolean; databaseFailure?: boolean } = {}) {
  let row = options.existing ? { role: 'staff', status: options.existing, display_name: 'Existing', supplier_id: null, organization_name: null, organization_status: null } : undefined;
  const writes: Array<{ sql: string; params: unknown[] }> = [];
  const query: typeof queryDatabase = async <T>(_url: string, sql: string, params: unknown[] = []) => {
    if (options.databaseFailure) throw new Error('database offline');
    if (sql.includes('WITH organization')) {
      writes.push({ sql, params });
      row = { role: params[1] as string, status: 'pending', display_name: params[2] as string,
        supplier_id: params[3] as null, organization_name: params[4] as null,
        organization_status: params[1] === 'supplier' ? 'pending' : null };
      return { rows: [] };
    }
    return { rows: (row ? [row] : []) as T[] };
  };
  const app = new Hono<AppEnv>();
  app.route('/registration', createRegistrationRoutes({
    authenticate: async (context, next) => { context.set('clerkUserId', 'verified-user'); await next(); },
    query,
    email: async () => { if (options.emailFailure) throw new Error('Clerk offline'); return options.email === undefined ? 'verified@example.test' : options.email; },
  }));
  app.onError(() => new Response(JSON.stringify({ error: 'Internal server error' }), { status: 500 }));
  const post = (body: unknown) => app.request('/registration', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) }, { DATABASE_URL: 'configured-in-test' });
  return { app, post, writes };
}
test('authenticated applicant can read an absent registration', async () => {
  const f = fixture();
  const response = await f.app.request('/registration', {}, { DATABASE_URL: 'test' });
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { account: null });
});
test('staff request is pending, audited, bound to session and retry-safe', async () => {
  const f = fixture();
  const body = { role: 'staff', displayName: 'Staff Name' };
  const response = await f.post(body);
  assert.equal(response.status, 201);
  assert.equal((await response.json()).account.status, 'pending');
  assert.equal(f.writes[0]!.params[0], 'verified-user');
  assert.equal(f.writes[0]!.params[3], null);
  assert.match(f.writes[0]!.sql, /registration_requested/);
  assert.match(f.writes[0]!.sql, /ON CONFLICT \(clerk_user_id\) DO NOTHING/);
  assert.equal((await f.post(body)).status, 200);
  assert.equal(f.writes.length, 1);
});
test('supplier registration atomically creates pending organization and account', async () => {
  const f = fixture();
  const response = await f.post({ role: 'supplier', displayName: 'Contact', organizationName: 'Store' });
  assert.equal(response.status, 201);
  const account = (await response.json()).account;
  assert.equal(account.organizationStatus, 'pending');
  assert.equal(account.supplierId, 'registration:verified-user');
  assert.equal(f.writes.length, 1);
  assert.equal(f.writes[0]!.params[5], 'verified@example.test');
});
test('registration cannot reactivate or change any existing account', async () => {
  for (const status of ['pending', 'active', 'suspended', 'deactivated']) {
    const f = fixture({ existing: status });
    const response = await f.post({ role: 'supplier', displayName: 'Changed', organizationName: 'New' });
    assert.equal(response.status, 200);
    assert.equal((await response.json()).account.status, status);
    assert.equal(f.writes.length, 0);
  }
});
test('unverified email and Clerk failures never write accounts', async () => {
  for (const options of [{ email: null }, { emailFailure: true }]) {
    const f = fixture(options);
    assert.equal((await f.post({ role: 'staff', displayName: 'Name' })).status, options.emailFailure ? 503 : 403);
    assert.equal(f.writes.length, 0);
  }
});
test('malformed and elevated requests never write accounts', async () => {
  const f = fixture();
  assert.equal((await f.post({ role: 'administrator', displayName: 'Name' })).status, 400);
  assert.equal(f.writes.length, 0);
  const response = await f.app.request('/registration', { method: 'POST', body: '{broken' }, { DATABASE_URL: 'test' });
  assert.equal(response.status, 400);
});
test('missing database and write failures do not report success', async () => {
  const f = fixture({ databaseFailure: true });
  assert.equal((await f.post({ role: 'staff', displayName: 'Name' })).status, 500);
  assert.equal((await f.app.request('/registration')).status, 503);
});
