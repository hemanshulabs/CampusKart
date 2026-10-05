import 'dotenv/config';
import { neon } from '@neondatabase/serverless';

const sql = neon(process.env.DATABASE_URL);

await sql.query(
  `CREATE TABLE IF NOT EXISTS cart_items (
     clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
     product_id TEXT NOT NULL REFERENCES catalog_products(id),
     quantity INTEGER NOT NULL CHECK (quantity > 0),
     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
     updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
     PRIMARY KEY (clerk_user_id, product_id)
   );`,
  [],
);
await sql.query(
  `CREATE INDEX IF NOT EXISTS cart_items_user_idx
     ON cart_items (clerk_user_id, updated_at);`,
  [],
);

console.log('cart schema ready');
