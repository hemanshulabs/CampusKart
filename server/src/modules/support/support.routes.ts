import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { validateSupportRequest } from './support.validation.js';

type SupportRow = {
  id: string;
  reference: string;
  order_id: string;
  order_reference: string;
  issue_type: string;
  message: string;
  status: string;
  created_at: string;
  clerk_user_id?: string;
};

function supportResponse(row: SupportRow) {
  return {
    id: row.id,
    reference: row.reference,
    orderId: row.order_id,
    orderReference: row.order_reference,
    issueType: row.issue_type,
    message: row.message,
    status: row.status,
    createdAt: row.created_at,
    ...(row.clerk_user_id ? { clerkUserId: row.clerk_user_id } : {}),
  };
}

export const supportRoutes = new Hono<AppEnv>();
supportRoutes.use('*', requireClerkSession);
supportRoutes.use('*', requireActiveCampusAccount);
supportRoutes.use('*', requireCampusRole('staff'));

supportRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<SupportRow>(databaseUrl, `
    SELECT sr.id, sr.reference, sr.order_id, o.order_reference,
           sr.issue_type, sr.message, sr.status, sr.created_at
    FROM support_requests sr
    JOIN orders o ON o.id = sr.order_id
    WHERE sr.clerk_user_id = $1
    ORDER BY sr.created_at DESC
    LIMIT 50
  `, [context.get('clerkUserId')]);
  return context.json({ requests: result.rows.map(supportResponse) });
});

supportRoutes.post('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const input = validateSupportRequest(await context.req.json().catch(() => null));
  if (!input) {
    return context.json({
      error: 'Choose an order and issue, then enter a message of 10 to 1000 characters',
    }, 400);
  }
  const id = crypto.randomUUID();
  const reference = `SUP-${id.replaceAll('-', '').slice(0, 12).toUpperCase()}`;
  const result = await queryDatabase<SupportRow>(databaseUrl, `
    WITH inserted AS (
      INSERT INTO support_requests
        (id, reference, clerk_user_id, order_id, issue_type, message)
      SELECT $1, $2, $3, o.id, $5, $6
      FROM orders o
      WHERE o.id = $4 AND o.clerk_user_id = $3
      RETURNING *
    )
    SELECT i.id, i.reference, i.order_id, o.order_reference,
           i.issue_type, i.message, i.status, i.created_at
    FROM inserted i JOIN orders o ON o.id = i.order_id
  `, [id, reference, context.get('clerkUserId'), input.orderId, input.issueType, input.message]);
  if (!result.rows[0]) return context.json({ error: 'Order not found' }, 404);
  return context.json({ request: supportResponse(result.rows[0]) }, 201);
});

export const supportAdminRoutes = new Hono<AppEnv>();
supportAdminRoutes.use('*', requireClerkSession);
supportAdminRoutes.use('*', requireActiveCampusAccount);
supportAdminRoutes.use('*', requireCampusRole('administrator'));

supportAdminRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<SupportRow>(databaseUrl, `
    SELECT sr.id, sr.reference, sr.clerk_user_id, sr.order_id, o.order_reference,
           sr.issue_type, sr.message, sr.status, sr.created_at
    FROM support_requests sr
    JOIN orders o ON o.id = sr.order_id
    ORDER BY sr.created_at DESC
    LIMIT 100
  `);
  return context.json({ requests: result.rows.map(supportResponse) });
});
