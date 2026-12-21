import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import test from 'node:test';
import { neon } from '@neondatabase/serverless';

const testDatabaseUrl = process.env.CAMPUSKART_TEST_DATABASE_URL;

test('concurrent checkout never oversells and retry returns the same order', {
  skip: !testDatabaseUrl && 'Set CAMPUSKART_TEST_DATABASE_URL to a disposable test database',
}, async () => {
  assert.ok(testDatabaseUrl);
  if (process.env.DATABASE_URL) {
    const testTarget = new URL(testDatabaseUrl);
    const appTarget = new URL(process.env.DATABASE_URL);
    assert.notEqual(
      `${testTarget.hostname}${testTarget.pathname}`,
      `${appTarget.hostname}${appTarget.pathname}`,
      'The test must target a different database host or database name',
    );
  }
  const sql = neon(testDatabaseUrl);
  const schema = await readFile(resolve('src/db/schema.sql'), 'utf8');
  for (const statement of schema.split(/;\s*(?=\n|$)/).map((value) => value.trim()).filter(Boolean)) {
    await sql.query(statement);
  }
  await sql.query(await readFile(resolve('src/db/order_placement.sql'), 'utf8'));

  const marker = crypto.randomUUID();
  const staffA = `test-staff-a-${marker}`;
  const staffB = `test-staff-b-${marker}`;
  const category = `test-category-${marker}`;
  const product = `test-product-${marker}`;
  const availableProduct = `test-available-${marker}`;
  const unavailableProduct = `test-unavailable-${marker}`;
  const orderIds = [`test-order-a-${marker}`, `test-order-b-${marker}`];
  try {
    for (const user of [staffA, staffB]) {
      await sql.query(
        "INSERT INTO campus_accounts (clerk_user_id, role, status) VALUES ($1, 'staff', 'active')",
        [user],
      );
    }
    await sql.query('INSERT INTO catalog_categories (id, name) VALUES ($1, $1)', [category]);
    await sql.query(`INSERT INTO catalog_products
      (id, category_id, supplier_id, name, price_minor, unit, stock_quantity, status, is_available)
      VALUES ($1, $2, 'test-supplier', 'Concurrent item', 125, 'each', 1, 'published', TRUE)`,
    [product, category]);
    for (const user of [staffA, staffB]) {
      await sql.query(
        'INSERT INTO cart_items (clerk_user_id, product_id, quantity) VALUES ($1, $2, 1)',
        [user, product],
      );
    }
    const place = (user: string, orderId: string, key: string) =>
      sql.query('SELECT * FROM campus_place_order($1, $2, $3, $4, $5, $6, $7, $8)',
        [user, key, orderId, `CK-${orderId}`, crypto.randomUUID(), 'Test pickup', 'Test window', '2026-10-05']);
    const [first, second] = await Promise.all([
      place(staffA, orderIds[0]!, 'parallel-a'),
      place(staffB, orderIds[1]!, 'parallel-b'),
    ]);
    assert.equal(first.length + second.length, 1);
    const winningUser = first.length ? staffA : staffB;
    const winningOrder = first.length ? first[0]! : second[0]!;
    const winningKey = first.length ? 'parallel-a' : 'parallel-b';
    const retry = await place(winningUser, `unused-${marker}`, winningKey);
    assert.equal(retry.length, 1);
    assert.equal(retry[0]!.pickup_date, '2026-10-05');
    assert.equal(retry[0]!.id, winningOrder.id);

    const stock = await sql.query('SELECT stock_quantity FROM catalog_products WHERE id = $1', [product]);
    const orders = await sql.query('SELECT id FROM orders WHERE id = ANY($1::text[])', [orderIds]);
    const items = await sql.query('SELECT order_id FROM order_items WHERE product_id = $1', [product]);
    const events = await sql.query('SELECT order_id FROM order_status_events WHERE order_id = $1', [winningOrder.id]);
    const payments = await sql.query('SELECT order_id FROM payment_records WHERE order_id = $1', [winningOrder.id]);
    assert.equal(stock[0]!.stock_quantity, 0);
    assert.equal(orders.length, 1);
    assert.equal(items.length, 1);
    assert.equal(events.length, 1);
    assert.equal(payments.length, 1);

    // A basket with one available and one unavailable item must write nothing.
    const losingUser = first.length ? staffB : staffA;
    await sql.query(`INSERT INTO catalog_products
      (id, category_id, supplier_id, name, price_minor, unit, stock_quantity, status, is_available)
      VALUES ($1, $3, 'test-supplier', $2, 125, 'each', $4, 'published', TRUE)`,
    [availableProduct, 'Available item', category, 1]);
    await sql.query(`INSERT INTO catalog_products
      (id, category_id, supplier_id, name, price_minor, unit, stock_quantity, status, is_available)
      VALUES ($1, $3, 'test-supplier', $2, 125, 'each', $4, 'published', TRUE)`,
    [unavailableProduct, 'Unavailable item', category, 0]);
    await sql.query('DELETE FROM cart_items WHERE clerk_user_id = $1', [losingUser]);
    for (const item of [availableProduct, unavailableProduct]) {
      await sql.query('INSERT INTO cart_items (clerk_user_id, product_id, quantity) VALUES ($1, $2, 1)',
        [losingUser, item]);
    }
    const rejected = await place(losingUser, `test-rejected-${marker}`, 'partial-basket');
    assert.equal(rejected.length, 0);
    const remaining = await sql.query('SELECT stock_quantity FROM catalog_products WHERE id = $1',
      [availableProduct]);
    assert.equal(remaining[0]!.stock_quantity, 1);
  } finally {
    await sql.query('DELETE FROM orders WHERE id = ANY($1::text[])',
      [[...orderIds, `test-rejected-${marker}`]]);
    await sql.query('DELETE FROM cart_items WHERE clerk_user_id = ANY($1::text[])', [staffA, staffB]);
    await sql.query('DELETE FROM catalog_products WHERE id = ANY($1::text[])',
      [[product, availableProduct, unavailableProduct]]);
    await sql.query('DELETE FROM catalog_categories WHERE id = $1', [category]);
    await sql.query('DELETE FROM campus_accounts WHERE clerk_user_id = ANY($1::text[])', [staffA, staffB]);
  }
});
