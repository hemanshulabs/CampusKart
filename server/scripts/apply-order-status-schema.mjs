import 'dotenv/config';
import { neon } from '@neondatabase/serverless';

const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) throw new Error('DATABASE_URL is required');

const sql = neon(databaseUrl);
await sql.query(`
  CREATE TABLE IF NOT EXISTS order_status_events (
    id TEXT PRIMARY KEY,
    order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    from_status TEXT,
    to_status TEXT NOT NULL CHECK (to_status IN ('placed', 'accepted', 'preparing', 'ready', 'completed', 'cancelled')),
    actor_clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  )
`);
await sql.query('CREATE INDEX IF NOT EXISTS order_status_events_order_idx ON order_status_events (order_id, created_at)');
console.log('order status schema ready');
