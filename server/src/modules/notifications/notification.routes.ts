import { Hono, type MiddlewareHandler } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { firebaseAccount, validDeviceToken } from './push.js';

export function createNotificationRoutes({
  authenticate = requireClerkSession, authorize = requireActiveCampusAccount, query = queryDatabase,
}: {
  authenticate?: MiddlewareHandler<AppEnv>;
  authorize?: MiddlewareHandler<AppEnv>;
  query?: typeof queryDatabase;
} = {}) {
  const notificationRoutes = new Hono<AppEnv>();
  notificationRoutes.use('*', authenticate);
  notificationRoutes.use('*', authorize);
  notificationRoutes.use('*', requireCampusRole('staff'));

  notificationRoutes.post('/devices', async (context) => {
    const database = runtimeValue(context.env, 'DATABASE_URL');
    if (!database) return context.json({ error: 'Database is not configured' }, 503);
    if (!firebaseAccount(runtimeValue(context.env, 'FIREBASE_SERVICE_ACCOUNT_JSON'))) return context.json({ error: 'Push notifications are not configured yet' }, 503);
    const body = await context.req.json<{ token?: unknown; previousToken?: unknown }>().catch(() => null);
    if (!validDeviceToken(body?.token)) return context.json({ error: 'Invalid device token' }, 400);
    if (body.previousToken !== undefined && !validDeviceToken(body.previousToken)) {
      return context.json({ error: 'Invalid previous device token' }, 400);
    }
    // Never remove another staff member's registration on rotation.
    await query(database, `WITH retired AS (
      DELETE FROM push_devices WHERE token = $3 AND token <> $1 AND clerk_user_id = $2
    )
    INSERT INTO push_devices (token, clerk_user_id) VALUES ($1, $2)
    ON CONFLICT (token) DO UPDATE SET clerk_user_id = $2, updated_at = NOW()`,
    [body.token, context.get('clerkUserId'), body.previousToken ?? null]);
    return context.json({ ok: true });
  });

  notificationRoutes.delete('/devices', async (context) => {
    const database = runtimeValue(context.env, 'DATABASE_URL');
    if (!database) return context.json({ error: 'Database is not configured' }, 503);
    const body = await context.req.json<{ token?: unknown }>().catch(() => null);
    if (!validDeviceToken(body?.token)) return context.json({ error: 'Invalid device token' }, 400);
    await query(database, 'DELETE FROM push_devices WHERE token = $1 AND clerk_user_id = $2', [body.token, context.get('clerkUserId')]);
    return context.json({ ok: true });
  });

  notificationRoutes.get('/', async (context) => {
    const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
    if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
    const result = await query<{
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
    const result = await query<{ id: string }>(databaseUrl,
      `UPDATE order_notifications
       SET is_read = TRUE
       WHERE id = $1 AND clerk_user_id = $2
       RETURNING id`,
      [context.req.param('notificationId'), context.get('clerkUserId')],
    );
    if (!result.rows[0]) return context.json({ error: 'Notification not found' }, 404);
    return context.json({ ok: true });
  });

  return notificationRoutes;
}

export const notificationRoutes = createNotificationRoutes();
