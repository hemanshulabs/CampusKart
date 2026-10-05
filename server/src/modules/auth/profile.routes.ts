import { Hono } from 'hono';
import { runtimeValue } from '../../types.js';
import type { AppEnv } from '../../types.js';
import { requireClerkSession } from './clerk.middleware.js';
import { findActiveCampusAccount } from './account.middleware.js';

const profileRoutes = new Hono<AppEnv>();

profileRoutes.use('*', requireClerkSession);
profileRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) {
    return context.json({ error: 'Database is not configured' }, 503);
  }

  const account = await findActiveCampusAccount(
    context.get('clerkUserId'),
    databaseUrl,
  );
  if (!account) {
    return context.json({ error: 'CampusKart access is not approved' }, 403);
  }

  return context.json({
    clerkUserId: account.clerk_user_id,
    role: account.role,
    status: account.status,
    displayName: account.display_name,
    supplierId: account.supplier_id,
  });
});

export { profileRoutes };
