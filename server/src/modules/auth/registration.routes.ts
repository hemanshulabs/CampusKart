import { createClerkClient } from '@clerk/backend';
import { Hono } from 'hono';
import type { MiddlewareHandler } from 'hono';
import { clerkConfig } from '../../config/env.js';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireClerkSession } from './clerk.middleware.js';
import { validateRegistration, verifiedPrimaryEmail } from './registration.validation.js';

type RegistrationRow = {
  role: string; status: string; display_name: string | null;
  supplier_id: string | null; organization_name: string | null; organization_status: string | null;
};

const readSql = `SELECT a.role, a.status, a.display_name, a.supplier_id,
  s.name AS organization_name, s.status AS organization_status
  FROM campus_accounts a LEFT JOIN supplier_organizations s ON s.id = a.supplier_id
  WHERE a.clerk_user_id = $1`;

function responseAccount(row: RegistrationRow | undefined) {
  return row ? {
    role: row.role, status: row.status, displayName: row.display_name,
    supplierId: row.supplier_id, organizationName: row.organization_name,
    organizationStatus: row.organization_status,
  } : null;
}

// Dependency injection is scoped to this router; production always verifies Clerk.
export function createRegistrationRoutes(dependencies: {
  authenticate?: MiddlewareHandler<AppEnv>;
  query?: typeof queryDatabase;
  email?: (userId: string, env: AppEnv['Bindings']) => Promise<string | null>;
} = {}) {
  const routes = new Hono<AppEnv>();
  const query = dependencies.query ?? queryDatabase;
  routes.use('*', dependencies.authenticate ?? requireClerkSession);
  routes.get('/', async (context) => {
    const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
    if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
    const result = await query<RegistrationRow>(databaseUrl, readSql, [context.get('clerkUserId')]);
    return context.json({ account: responseAccount(result.rows[0]) });
  });
  routes.post('/', async (context) => {
    const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
    if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
    let input: ReturnType<typeof validateRegistration>;
    try { input = validateRegistration(await context.req.json()); }
    catch (error) { return context.json({ error: error instanceof Error ? error.message : 'Invalid registration' }, 400); }
    const userId = context.get('clerkUserId');
    let email: string | null;
    try {
      if (dependencies.email) email = await dependencies.email(userId, context.env);
      else {
        const config = clerkConfig(context.env);
        const clerk = createClerkClient({ secretKey: config.secretKey!, publishableKey: config.publishableKey! });
        email = verifiedPrimaryEmail(await clerk.users.getUser(userId));
      }
    } catch { return context.json({ error: 'Unable to check email verification. Please retry.' }, 503); }
    if (!email) return context.json({ error: 'Verify your primary email before requesting access' }, 403);
    // Never change an existing account, including suspended/deactivated accounts.
    const existing = await query<RegistrationRow>(databaseUrl, readSql, [userId]);
    if (existing.rows[0]) return context.json({ account: responseAccount(existing.rows[0]) });
    const supplierId = input.role === 'supplier' ? `registration:${userId}` : null;
    // One atomic statement; deterministic organization ID and ON CONFLICT make retries safe.
    await query(databaseUrl, `WITH organization AS (
      INSERT INTO supplier_organizations (id, name, contact_name, contact_email, status)
      SELECT $4::text, $5::text, $3::text, $6::text, 'pending'
      WHERE $2 = 'supplier' AND NOT EXISTS (SELECT 1 FROM campus_accounts WHERE clerk_user_id = $1)
      ON CONFLICT (id) DO NOTHING RETURNING id
    ), account AS (
      INSERT INTO campus_accounts (clerk_user_id, role, status, display_name, supplier_id, contact_email)
      SELECT $1, $2, 'pending', $3, $4, $6 FROM (SELECT COUNT(*) FROM organization) dependency
      ON CONFLICT (clerk_user_id) DO NOTHING RETURNING clerk_user_id
    ) INSERT INTO access_audit_events
      (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
      SELECT $7, clerk_user_id, 'campus_account', clerk_user_id, 'registration_requested',
      'Verified email registration; administrator approval required', $8::jsonb FROM account`,
    [userId, input.role, input.displayName, supplierId, input.organizationName, email,
      crypto.randomUUID(), JSON.stringify({ requestedRole: input.role, status: 'pending' })]);
    const result = await query<RegistrationRow>(databaseUrl, readSql, [userId]);
    return context.json({ account: responseAccount(result.rows[0]) }, 201);
  });
  return routes;
}

export const registrationRoutes = createRegistrationRoutes();
