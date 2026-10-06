import type { MiddlewareHandler } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';

export type CampusRole = 'staff' | 'supplier' | 'administrator';
export type CampusAccount = {
  clerk_user_id: string;
  role: CampusRole;
  status: 'pending' | 'active' | 'suspended' | 'deactivated';
  display_name: string | null;
  supplier_id: string | null;
};

export async function findActiveCampusAccount(
  clerkUserId: string,
  databaseUrl: string | undefined,
): Promise<CampusAccount | null> {
  if (!databaseUrl) return null;

  const result = await queryDatabase<CampusAccount>(databaseUrl,
    `SELECT clerk_user_id, role, status, display_name, supplier_id
     FROM campus_accounts
     WHERE clerk_user_id = $1 AND status = 'active'
       AND (role <> 'supplier' OR EXISTS (
         SELECT 1 FROM supplier_organizations
         WHERE id = campus_accounts.supplier_id AND status = 'active'
       ))
     LIMIT 1`,
    [clerkUserId],
  );

  return result.rows[0] ?? null;
}

export const requireActiveCampusAccount: MiddlewareHandler<AppEnv> = async (context, next) => {
  const account = await findActiveCampusAccount(
    context.get('clerkUserId'),
    runtimeValue(context.env, 'DATABASE_URL'),
  );
  if (!account) {
    return context.json({ error: 'CampusKart access is not approved' }, 403);
  }

  context.set('campusAccount', account);
  await next();
};
