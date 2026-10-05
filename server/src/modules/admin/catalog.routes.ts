import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { catalogReviewTransition, type CatalogReviewAction } from './catalog.validation.js';

const reviewEventActions = {
  approve: 'approved',
  reject: 'rejected',
  pause: 'paused',
  resume: 'resumed',
} as const;

const catalogAdminRoutes = new Hono<AppEnv>();
catalogAdminRoutes.use('*', requireClerkSession);
catalogAdminRoutes.use('*', requireActiveCampusAccount);
catalogAdminRoutes.use('*', requireCampusRole('administrator'));

type ReviewProduct = {
  id: string;
  supplier_id: string;
  category_id: string;
  name: string;
  price_minor: number;
  unit: string;
  stock_quantity: number;
  status: 'draft' | 'pending_review' | 'published' | 'paused';
  is_available: boolean;
};

type AdminCatalogProduct = ReviewProduct & {
  category_name: string;
  description: string | null;
  image_url: string | null;
  updated_at: string;
};

function reviewProductResponse(product: ReviewProduct) {
  return {
    id: product.id,
    supplierId: product.supplier_id,
    categoryId: product.category_id,
    name: product.name,
    priceMinor: product.price_minor,
    unit: product.unit,
    stockQuantity: product.stock_quantity,
    status: product.status,
    isAvailable: product.is_available,
  };
}

function adminProductResponse(product: AdminCatalogProduct) {
  return {
    ...reviewProductResponse(product),
    categoryName: product.category_name,
    description: product.description,
    imageUrl: product.image_url,
    updatedAt: product.updated_at,
  };
}

async function recordReviewChange(
  databaseUrl: string,
  productId: string,
  actorClerkUserId: string,
  action: 'approved' | 'rejected' | 'paused' | 'resumed',
  changedFields: unknown,
) {
  await queryDatabase(databaseUrl,
    `INSERT INTO catalog_change_events
       (id, product_id, actor_clerk_user_id, action, changed_fields)
     VALUES ($1, $2, $3, $4, $5::jsonb)`,
    [crypto.randomUUID(), productId, actorClerkUserId, action, JSON.stringify(changedFields)],
  );
}

catalogAdminRoutes.get('/review', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<ReviewProduct>(databaseUrl,
    `SELECT id, supplier_id, category_id, name, price_minor, unit,
            stock_quantity, status, is_available
     FROM catalog_products
     WHERE status = 'pending_review'
     ORDER BY updated_at ASC, name`,
  );
  return context.json({ products: result.rows.map(reviewProductResponse) });
});

catalogAdminRoutes.get('/products', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const status = context.req.query('status')?.trim() ?? '';
  const query = context.req.query('query')?.trim() ?? '';
  const result = await queryDatabase<AdminCatalogProduct>(databaseUrl,
    `SELECT p.id, p.supplier_id, p.category_id, c.name AS category_name,
            p.name, p.description, p.price_minor, p.unit, p.stock_quantity,
            p.status, p.is_available, p.image_url, p.updated_at
     FROM catalog_products p
     JOIN catalog_categories c ON c.id = p.category_id
     WHERE ($1 = '' OR p.status = $1)
       AND ($2 = '' OR p.name ILIKE '%' || $2 || '%' OR p.supplier_id ILIKE '%' || $2 || '%')
     ORDER BY p.updated_at DESC, p.name`,
    [status, query],
  );
  return context.json({ products: result.rows.map(adminProductResponse) });
});

catalogAdminRoutes.get('/categories', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<{
    id: string; name: string; sort_order: number; is_active: boolean;
  }>(databaseUrl,
    `SELECT id, name, sort_order, is_active
     FROM catalog_categories
     ORDER BY sort_order, name`,
  );
  return context.json({ categories: result.rows.map((category) => ({
    id: category.id,
    name: category.name,
    sortOrder: category.sort_order,
    isActive: category.is_active,
  })) });
});

catalogAdminRoutes.post('/categories', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let body: { name?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  if (typeof body.name !== 'string' || body.name.trim().length < 2) {
    return context.json({ error: 'Category name must contain at least 2 characters' }, 400);
  }
  if (typeof body.reason !== 'string' || body.reason.trim().length < 3) {
    return context.json({ error: 'A reason of at least 3 characters is required' }, 400);
  }
  const result = await queryDatabase<{
    id: string; name: string; sort_order: number; is_active: boolean;
  }>(databaseUrl,
    `INSERT INTO catalog_categories (id, name, sort_order, is_active)
     VALUES ($1, $2, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM catalog_categories), TRUE)
     RETURNING id, name, sort_order, is_active`,
    [crypto.randomUUID(), body.name.trim()],
  );
  const category = result.rows[0]!;
  await queryDatabase(databaseUrl,
    `INSERT INTO access_audit_events
       (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
     VALUES ($1, $2, 'catalog_category', $3, 'category_created', $4, $5::jsonb)`,
    [crypto.randomUUID(), context.get('clerkUserId'), category.id, body.reason.trim(),
      JSON.stringify({ name: category.name, isActive: true })],
  );
  return context.json({ category: {
    id: category.id, name: category.name, sortOrder: category.sort_order, isActive: category.is_active,
  } }, 201);
});

catalogAdminRoutes.patch('/categories/:categoryId', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let body: { isActive?: unknown; reason?: unknown } = {};
  try {
    body = await context.req.json<typeof body>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  if (typeof body.isActive !== 'boolean') {
    return context.json({ error: 'isActive must be true or false' }, 400);
  }
  if (typeof body.reason !== 'string' || body.reason.trim().length < 3) {
    return context.json({ error: 'A reason of at least 3 characters is required' }, 400);
  }
  const result = await queryDatabase<{
    id: string; name: string; sort_order: number; is_active: boolean;
  }>(databaseUrl,
    `UPDATE catalog_categories SET is_active = $2
     WHERE id = $1
     RETURNING id, name, sort_order, is_active`,
    [context.req.param('categoryId'), body.isActive],
  );
  const category = result.rows[0];
  if (!category) return context.json({ error: 'Category not found' }, 404);
  await queryDatabase(databaseUrl,
    `INSERT INTO access_audit_events
       (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
     VALUES ($1, $2, 'catalog_category', $3, 'category_status_updated', $4, $5::jsonb)`,
    [crypto.randomUUID(), context.get('clerkUserId'), category.id, body.reason.trim(),
      JSON.stringify({ isActive: category.is_active })],
  );
  return context.json({ category: {
    id: category.id, name: category.name, sortOrder: category.sort_order, isActive: category.is_active,
  } });
});

catalogAdminRoutes.get('/products/:productId/history', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<{
    id: string;
    actor_clerk_user_id: string;
    action: string;
    changed_fields: unknown;
    created_at: string;
  }>(databaseUrl,
    `SELECT id, actor_clerk_user_id, action, changed_fields, created_at
     FROM catalog_change_events
     WHERE product_id = $1
     ORDER BY created_at DESC`,
    [context.req.param('productId')],
  );
  return context.json({
    events: result.rows.map((event) => ({
      id: event.id,
      actorClerkUserId: event.actor_clerk_user_id,
      action: event.action,
      changedFields: event.changed_fields,
      createdAt: event.created_at,
    })),
  });
});

catalogAdminRoutes.patch('/products/:productId/review', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);

  let body: { action?: unknown } = {};
  try {
    body = await context.req.json<{ action?: unknown }>();
  } catch {
    return context.json({ error: 'Request body must be valid JSON' }, 400);
  }
  const action = body.action;
  if (action !== 'approve' && action !== 'reject' && action !== 'pause' && action !== 'resume') {
    return context.json({ error: 'Review action must be approve, reject, pause, or resume' }, 400);
  }

  const productId = context.req.param('productId');
  const current = await queryDatabase<{ status: ReviewProduct['status'] }>(databaseUrl,
    'SELECT status FROM catalog_products WHERE id = $1',
    [productId],
  );
  const currentStatus = current.rows[0]?.status;
  if (!currentStatus) return context.json({ error: 'Product not found' }, 404);
  const transition = catalogReviewTransition(currentStatus, action as CatalogReviewAction);
  if (!transition) {
    return context.json({ error: `Cannot ${action} a product in ${currentStatus} status` }, 409);
  }

  const result = await queryDatabase<ReviewProduct>(databaseUrl,
    `UPDATE catalog_products
     SET status = $2, is_available = $3, updated_at = NOW()
     WHERE id = $1 AND status = $4
     RETURNING id, supplier_id, category_id, name, price_minor, unit,
               stock_quantity, status, is_available`,
    [productId, transition.to, transition.isAvailable, transition.from],
  );
  if (!result.rows[0]) return context.json({ error: 'Product changed before this review action. Refresh and try again.' }, 409);
  await recordReviewChange(
    databaseUrl,
    productId,
    context.get('clerkUserId'),
    reviewEventActions[action],
    { fromStatus: transition.from, toStatus: transition.to, isAvailable: transition.isAvailable },
  );
  return context.json({ product: reviewProductResponse(result.rows[0]) });
});

export { catalogAdminRoutes };
