import 'dotenv/config';
import { neon } from '@neondatabase/serverless';

const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) throw new Error('DATABASE_URL is required');

const sql = neon(databaseUrl);
await sql.query(`
  CREATE TABLE IF NOT EXISTS orders (
    id TEXT PRIMARY KEY,
    order_reference TEXT NOT NULL UNIQUE,
    clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
    status TEXT NOT NULL CHECK (status IN ('placed', 'accepted', 'preparing', 'ready', 'completed', 'cancelled')),
    pickup_location TEXT NOT NULL,
    pickup_window TEXT NOT NULL,
    total_minor INTEGER NOT NULL CHECK (total_minor >= 0),
    idempotency_key TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (clerk_user_id, idempotency_key)
  )
`);
await sql.query('CREATE INDEX IF NOT EXISTS orders_user_idx ON orders (clerk_user_id, created_at DESC)');
await sql.query(`
  CREATE TABLE IF NOT EXISTS order_items (
    order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id TEXT NOT NULL REFERENCES catalog_products(id),
    product_name TEXT NOT NULL,
    supplier_id TEXT NOT NULL,
    unit_price_minor INTEGER NOT NULL CHECK (unit_price_minor >= 0),
    unit TEXT NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (order_id, product_id)
  )
`);
await sql.query('ALTER TABLE order_items ADD COLUMN IF NOT EXISTS supplier_id TEXT');
await sql.query(`
  UPDATE order_items oi
  SET supplier_id = p.supplier_id
  FROM catalog_products p
  WHERE oi.product_id = p.id AND oi.supplier_id IS NULL
`);
await sql.query('ALTER TABLE order_items ALTER COLUMN supplier_id SET NOT NULL');
console.log('order schema ready');
