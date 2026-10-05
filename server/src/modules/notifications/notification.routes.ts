import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';

const notificationRoutes = new Hono<AppEnv>();
notificationRoutes.use('*', requireClerkSession);
notificationRoutes.use('*', requireActiveCampusAccount);
notificationRoutes.use('*', requireCampusRole('staff'));

notificationRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<{
    id: string;
    order_id: string;
    title: string;
    body: string;
    is_read: boolean;
    created_at: string;
  }>(databaseUrl,
    `SELECT id, order_id, title, body, is_read, created_at
     FROM order_notifications
     WHERE clerk_user_id = $1
     ORDER BY created_at DESC
     LIMIT 100`,
    [context.get('clerkUserId')],
  );
  return context.json({
    notifications: result.rows.map((notification) => ({
      id: notification.id,
      orderId: notification.order_id,
      title: notification.title,
      body: notification.body,
      isRead: notification.is_read,
      createdAt: notification.created_at,
    })),
  });
});

notificationRoutes.patch('/:notificationId/read', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  const result = await queryDatabase<{ id: string }>(databaseUrl,
    `UPDATE order_notifications
     SET is_read = TRUE
     WHERE id = $1 AND clerk_user_id = $2
     RETURNING id`,
    [context.req.param('notificationId'), context.get('clerkUserId')],
  );
  if (!result.rows[0]) return context.json({ error: 'Notification not found' }, 404);
  return context.json({ ok: true });
});

export { notificationRoutes };
