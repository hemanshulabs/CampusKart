import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import { runtimeValue } from '../../types.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';

const catalogRoutes = new Hono<import('../../types.js').AppEnv>();

catalogRoutes.use('*', requireClerkSession);
catalogRoutes.use('*', requireActiveCampusAccount);

catalogRoutes.get('/categories', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  const result = await queryDatabase<{
    id: string;
    name: string;
    sort_order: number;
  }>(databaseUrl,
    `SELECT id, name, sort_order
     FROM catalog_categories
     WHERE is_active = TRUE
     ORDER BY sort_order, name`,
  );

  return context.json({ categories: result.rows });
});

catalogRoutes.get('/products/:id', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  const result = await queryDatabase<{
    id: string;
    name: string;
    description: string | null;
    category_id: string;
    category_name: string;
    supplier_id: string;
    price_minor: number;
    unit: string;
    stock_quantity: number;
    image_url: string | null;
  }>(databaseUrl,
    `SELECT p.id, p.name, p.description, p.category_id,
            c.name AS category_name, p.supplier_id, p.price_minor,
            p.unit, p.stock_quantity, p.image_url
     FROM catalog_products p
     JOIN catalog_categories c ON c.id = p.category_id
     WHERE p.id = $1
       AND p.status = 'published'
       AND p.is_available = TRUE
       AND c.is_active = TRUE`,
    [context.req.param('id')],
  );

  const product = result.rows[0];
  if (!product) return context.json({ error: 'Product not found' }, 404);

  return context.json({
    product: {
      id: product.id,
      name: product.name,
      description: product.description,
      categoryId: product.category_id,
      categoryName: product.category_name,
      supplierId: product.supplier_id,
      priceMinor: product.price_minor,
      unit: product.unit,
      stockQuantity: product.stock_quantity,
      imageUrl: product.image_url,
    },
  });
});

catalogRoutes.get('/products', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  const query = context.req.query('query')?.trim() ?? '';
  const categoryId = context.req.query('categoryId')?.trim() ?? '';
  const requestedLimit = Number(context.req.query('limit') ?? 24);
  const limit = Number.isInteger(requestedLimit)
    ? Math.min(Math.max(requestedLimit, 1), 50)
    : 24;
  const requestedOffset = Number(context.req.query('offset') ?? 0);
  const offset = Number.isInteger(requestedOffset) ? Math.max(requestedOffset, 0) : 0;

  const result = await queryDatabase<{
    id: string;
    name: string;
    description: string | null;
    category_id: string;
    category_name: string;
    supplier_id: string;
    price_minor: number;
    unit: string;
    stock_quantity: number;
    image_url: string | null;
  }>(databaseUrl,
    `SELECT p.id, p.name, p.description, p.category_id,
            c.name AS category_name, p.supplier_id, p.price_minor,
            p.unit, p.stock_quantity, p.image_url
     FROM catalog_products p
     JOIN catalog_categories c ON c.id = p.category_id
     WHERE p.status = 'published'
       AND p.is_available = TRUE
       AND c.is_active = TRUE
       AND ($1 = '' OR p.name ILIKE '%' || $1 || '%' OR p.description ILIKE '%' || $1 || '%')
       AND ($2 = '' OR p.category_id = $2)
     ORDER BY p.name
     LIMIT $3 OFFSET $4`,
    [query, categoryId, limit, offset],
  );

  return context.json({
    products: result.rows.map((product) => ({
      id: product.id,
      name: product.name,
      description: product.description,
      categoryId: product.category_id,
      categoryName: product.category_name,
      supplierId: product.supplier_id,
      priceMinor: product.price_minor,
      unit: product.unit,
      stockQuantity: product.stock_quantity,
      imageUrl: product.image_url,
    })),
    query,
    categoryId: categoryId || null,
    limit,
    offset,
  });
});

export { catalogRoutes };
