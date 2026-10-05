import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { validateSupplierProductInput, type SupplierProductInput } from './product.validation.js';

const productRoutes = new Hono<AppEnv>();
productRoutes.use('*', requireClerkSession);
productRoutes.use('*', requireActiveCampusAccount);
productRoutes.use('*', requireCampusRole('supplier'));

type ProductRow = {
  id: string;
  category_id: string;
  supplier_id: string;
  name: string;
  description: string | null;
  price_minor: number;
  unit: string;
  stock_quantity: number;
  image_url: string | null;
  status: string;
  is_available: boolean;
};

function productResponse(product: ProductRow) {
  return {
    id: product.id,
    categoryId: product.category_id,
    supplierId: product.supplier_id,
    name: product.name,
    description: product.description,
    priceMinor: product.price_minor,
    unit: product.unit,
    stockQuantity: product.stock_quantity,
    imageUrl: product.image_url,
    status: product.status,
    isAvailable: product.is_available,
  };
}

function supplierId(context: { get: (key: 'campusAccount') => AppEnv['Variables']['campusAccount'] }) {
  return context.get('campusAccount').supplier_id;
}

async function recordCatalogChange(
  databaseUrl: string,
  productId: string,
  actorClerkUserId: string,
  action: 'created' | 'updated',
  changedFields: unknown,
) {
  await queryDatabase(databaseUrl,
    `INSERT INTO catalog_change_events
       (id, product_id, actor_clerk_user_id, action, changed_fields)
     VALUES ($1, $2, $3, $4, $5::jsonb)`,
    [crypto.randomUUID(), productId, actorClerkUserId, action, JSON.stringify(changedFields)],
  );
}

productRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  const currentSupplierId = supplierId(context);
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  if (!currentSupplierId) return context.json({ error: 'Supplier organization is not configured' }, 403);

  const result = await queryDatabase<ProductRow>(databaseUrl,
    `SELECT id, category_id, supplier_id, name, description, price_minor, unit,
            stock_quantity, image_url, status, is_available
     FROM catalog_products
     WHERE supplier_id = $1
     ORDER BY updated_at DESC, name`,
    [currentSupplierId],
  );
  return context.json({ products: result.rows.map(productResponse) });
});

productRoutes.post('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  const currentSupplierId = supplierId(context);
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  if (!currentSupplierId) return context.json({ error: 'Supplier organization is not configured' }, 403);

  let body: SupplierProductInput;
  try {
    body = await context.req.json<SupplierProductInput>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  let input;
  try {
    input = validateSupplierProductInput(body, true);
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }

  const category = await queryDatabase<{ id: string }>(databaseUrl,
    'SELECT id FROM catalog_categories WHERE id = $1 AND is_active = TRUE',
    [input.categoryId]);
  if (!category.rows[0]) return context.json({ error: 'Active category not found' }, 400);

  const result = await queryDatabase<ProductRow>(databaseUrl,
    `INSERT INTO catalog_products
       (id, category_id, supplier_id, name, description, price_minor, unit,
        stock_quantity, image_url, status, is_available)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'pending_review', FALSE)
     RETURNING id, category_id, supplier_id, name, description, price_minor, unit,
               stock_quantity, image_url, status, is_available`,
    [crypto.randomUUID(), input.categoryId, currentSupplierId, input.name,
      input.description ?? null, input.priceMinor, input.unit, input.stockQuantity,
      input.imageUrl ?? null],
  );
  await recordCatalogChange(databaseUrl, result.rows[0]!.id, context.get('clerkUserId'), 'created', input);
  return context.json({ product: productResponse(result.rows[0]!) }, 201);
});

productRoutes.patch('/:productId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  const currentSupplierId = supplierId(context);
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  if (!currentSupplierId) return context.json({ error: 'Supplier organization is not configured' }, 403);

  let body: SupplierProductInput;
  try {
    body = await context.req.json<SupplierProductInput>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  let input;
  try {
    input = validateSupplierProductInput(body, false);
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }

  if (input.categoryId) {
    const category = await queryDatabase<{ id: string }>(databaseUrl,
      'SELECT id FROM catalog_categories WHERE id = $1 AND is_active = TRUE',
      [input.categoryId]);
    if (!category.rows[0]) return context.json({ error: 'Active category not found' }, 400);
  }

  const catalogChanged = input.name !== undefined || input.description !== undefined ||
    input.categoryId !== undefined || input.priceMinor !== undefined ||
    input.unit !== undefined || input.imageUrl !== undefined;
  const result = await queryDatabase<ProductRow>(databaseUrl,
    `UPDATE catalog_products
     SET name = COALESCE($2, name),
         description = COALESCE($3, description),
         category_id = COALESCE($4, category_id),
         price_minor = COALESCE($5, price_minor),
         unit = COALESCE($6, unit),
         stock_quantity = COALESCE($7, stock_quantity),
         image_url = COALESCE($8, image_url),
         status = CASE WHEN $9 THEN 'pending_review' ELSE status END,
         is_available = CASE WHEN $9 THEN FALSE ELSE is_available END,
         updated_at = NOW()
     WHERE id = $1 AND supplier_id = $10
     RETURNING id, category_id, supplier_id, name, description, price_minor, unit,
               stock_quantity, image_url, status, is_available`,
    [context.req.param('productId'), input.name, input.description, input.categoryId,
      input.priceMinor, input.unit, input.stockQuantity, input.imageUrl,
      catalogChanged, currentSupplierId],
  );
  if (!result.rows[0]) return context.json({ error: 'Product not found' }, 404);
  await recordCatalogChange(
    databaseUrl,
    result.rows[0].id,
    context.get('clerkUserId'),
    'updated',
    input,
  );
  return context.json({ product: productResponse(result.rows[0]) });
});

export { productRoutes };
