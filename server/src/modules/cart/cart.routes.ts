import { Hono } from 'hono';

import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import {
  cartSubtotalMinor,
  hasSufficientStock,
  validateCartQuantity,
} from './cart.policy.js';

const cartRoutes = new Hono<AppEnv>();
cartRoutes.use('*', requireClerkSession);
cartRoutes.use('*', requireActiveCampusAccount);
cartRoutes.use('*', requireCampusRole('staff'));

async function readCart(databaseUrl: string, clerkUserId: string) {
  const result = await queryDatabase<{
    product_id: string;
    name: string;
    category_name: string;
    price_minor: number;
    unit: string;
    stock_quantity: number;
    image_url: string | null;
    quantity: number;
  }>(databaseUrl,
    `SELECT ci.product_id, p.name, c.name AS category_name,
            p.price_minor, p.unit, p.stock_quantity, p.image_url, ci.quantity
     FROM cart_items ci
     JOIN catalog_products p ON p.id = ci.product_id
     JOIN catalog_categories c ON c.id = p.category_id
     WHERE ci.clerk_user_id = $1
       AND p.status = 'published'
       AND p.is_available = TRUE
       AND c.is_active = TRUE
     ORDER BY ci.updated_at DESC, p.name`,
    [clerkUserId],
  );

  const items = result.rows.map((item) => ({
    productId: item.product_id,
    name: item.name,
    categoryName: item.category_name,
    priceMinor: item.price_minor,
    unit: item.unit,
    stockQuantity: item.stock_quantity,
    imageUrl: item.image_url,
    quantity: item.quantity,
    available: item.quantity <= item.stock_quantity,
  }));
  return {
    items,
    subtotalMinor: cartSubtotalMinor(items),
  };
}

cartRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  return context.json(await readCart(databaseUrl, context.get('clerkUserId')));
});

cartRoutes.put('/items/:productId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  let body: { quantity?: unknown } = {};
  try {
    body = await context.req.json<{ quantity?: unknown }>();
  } catch {
    // The validation below returns a clear 400 response for malformed input.
  }
  const quantity = validateCartQuantity(body.quantity);
  if (quantity === null) {
    return context.json({ error: 'Quantity must be a whole number from 1 to 99' }, 400);
  }

  const product = await queryDatabase<{ stock_quantity: number }>(databaseUrl,
    `SELECT stock_quantity
     FROM catalog_products
     WHERE id = $1 AND status = 'published' AND is_available = TRUE`,
    [context.req.param('productId')],
  );
  if (!product.rows[0]) return context.json({ error: 'Product is not available' }, 404);
  if (!hasSufficientStock(quantity, product.rows[0].stock_quantity)) {
    return context.json({ error: 'Requested quantity exceeds current stock' }, 409);
  }

  await queryDatabase(databaseUrl,
    `INSERT INTO cart_items (clerk_user_id, product_id, quantity)
     VALUES ($1, $2, $3)
     ON CONFLICT (clerk_user_id, product_id)
     DO UPDATE SET quantity = EXCLUDED.quantity, updated_at = NOW()`,
    [context.get('clerkUserId'), context.req.param('productId'), quantity],
  );
  return context.json(await readCart(databaseUrl, context.get('clerkUserId')));
});

cartRoutes.delete('/items/:productId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  await queryDatabase(databaseUrl,
    'DELETE FROM cart_items WHERE clerk_user_id = $1 AND product_id = $2',
    [context.get('clerkUserId'), context.req.param('productId')],
  );
  return context.json(await readCart(databaseUrl, context.get('clerkUserId')));
});

cartRoutes.delete('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  await queryDatabase(databaseUrl, 'DELETE FROM cart_items WHERE clerk_user_id = $1', [context.get('clerkUserId')]);
  return context.json({ items: [], subtotalMinor: 0 });
});

export { cartRoutes };
