import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import test from 'node:test';
import { neon } from '@neondatabase/serverless';
import { app } from '../src/app.js';

const databaseUrl = process.env.CAMPUSKART_TEST_DATABASE_URL;
const tokens = {
  staff: process.env.CAMPUSKART_TEST_STAFF_TOKEN,
  supplier: process.env.CAMPUSKART_TEST_SUPPLIER_TOKEN,
  administrator: process.env.CAMPUSKART_TEST_ADMIN_TOKEN,
};
const configured = Boolean(
  databaseUrl && process.env.CLERK_SECRET_KEY && process.env.CLERK_PUBLISHABLE_KEY &&
  tokens.staff && tokens.supplier && tokens.administrator,
);

function subject(token: string): string {
  const payload = token.split('.')[1];
  assert.ok(payload, 'A Clerk JWT is required');
  const claims = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')) as { sub?: string };
  assert.ok(claims.sub);
  return claims.sub;
}

test('verified Clerk sessions receive only their server-owned role access', {
  skip: !configured && 'Set a disposable test database, Clerk keys, and three fresh role tokens',
}, async () => {
  assert.ok(databaseUrl);
  if (process.env.DATABASE_URL) {
    const testTarget = new URL(databaseUrl);
    const appTarget = new URL(process.env.DATABASE_URL);
    assert.notEqual(`${testTarget.hostname}${testTarget.pathname}`,
      `${appTarget.hostname}${appTarget.pathname}`);
  }
  const sql = neon(databaseUrl);
  const schema = await readFile(resolve('src/db/schema.sql'), 'utf8');
  for (const statement of schema.split(/;\s*(?=\n|$)/).map((value) => value.trim()).filter(Boolean)) {
    await sql.query(statement);
  }
  const users = Object.entries(tokens).map(([role, token]) => ({
    role,
    token: token!,
    id: subject(token!),
  }));
  assert.equal(new Set(users.map((user) => user.id)).size, 3);
  const bindings = {
    DATABASE_URL: databaseUrl,
    CLERK_SECRET_KEY: process.env.CLERK_SECRET_KEY!,
    CLERK_PUBLISHABLE_KEY: process.env.CLERK_PUBLISHABLE_KEY!,
    CLERK_AUTHORIZED_PARTIES: process.env.CLERK_AUTHORIZED_PARTIES,
  };
  const request = (path: string, token: string) =>
    app.request(path, { headers: { Authorization: `Bearer ${token}` } }, bindings);
  const createdUsers: string[] = [];
  const testSupplierId = `auth-test:${crypto.randomUUID()}`;
  let supplierCreated = false;
  try {
    for (const user of users) {
      const current = await sql.query('SELECT clerk_user_id FROM campus_accounts WHERE clerk_user_id = $1',
        [user.id]);
      assert.equal(current.length, 0, 'Use fresh Clerk users in the disposable test database');
      if (user.role === 'supplier') {
        await sql.query("INSERT INTO supplier_organizations (id, name, status) VALUES ($1, 'Auth test supplier', 'active')", [testSupplierId]);
        supplierCreated = true;
      }
      await sql.query(
        "INSERT INTO campus_accounts (clerk_user_id, role, status, supplier_id) VALUES ($1, $2, 'active', $3)",
        [user.id, user.role, user.role === 'supplier' ? testSupplierId : null],
      );
      createdUsers.push(user.id);
    }
    for (const user of users) {
      const profile = await request('/api/v1/me', user.token);
      assert.equal(profile.status, 200, user.role);
      assert.equal((await profile.json()).role, user.role);
      const admin = await request('/api/v1/admin/accounts', user.token);
      assert.equal(admin.status, user.role === 'administrator' ? 200 : 403, user.role);
      const cart = await request('/api/v1/cart', user.token);
      assert.equal(cart.status, user.role === 'staff' ? 200 : 403, user.role);
      const supplier = await request('/api/v1/supplier/products', user.token);
      assert.equal(supplier.status, user.role === 'supplier' ? 200 : 403, user.role);
      const staffSupport = await request('/api/v1/support', user.token);
      assert.equal(staffSupport.status, user.role === 'staff' ? 200 : 403, user.role);
      const adminSupport = await request('/api/v1/admin/support', user.token);
      assert.equal(adminSupport.status, user.role === 'administrator' ? 200 : 403, user.role);
    }
    await sql.query("UPDATE campus_accounts SET status = 'suspended' WHERE clerk_user_id = $1",
      [users[0]!.id]);
    const suspended = await request('/api/v1/me', users[0]!.token);
    assert.equal(suspended.status, 403);
  } finally {
    await sql.query('DELETE FROM campus_accounts WHERE clerk_user_id = ANY($1::text[])',
      [createdUsers]);
    if (supplierCreated) await sql.query('DELETE FROM supplier_organizations WHERE id = $1', [testSupplierId]);
  }
});
