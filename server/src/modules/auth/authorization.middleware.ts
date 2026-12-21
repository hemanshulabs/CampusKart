import type { MiddlewareHandler } from 'hono';
import type { AppEnv } from '../../types.js';
import type { CampusRole } from './account.middleware.js';

/**
 * Server-side role guard. Route handlers must still enforce ownership and
 * resource-specific rules; this guard only answers whether the account role
 * may enter the route at all.
 */
export function hasCampusRole(
  account: AppEnv['Variables']['campusAccount'],
  ...allowedRoles: CampusRole[]
): boolean {
  return allowedRoles.includes(account.role);
}

export function requireCampusRole(
  ...allowedRoles: CampusRole[]
): MiddlewareHandler<AppEnv> {
  return async (context, next) => {
    if (!hasCampusRole(context.get('campusAccount'), ...allowedRoles)) {
      return context.json({ error: 'This account is not allowed to perform this action' }, 403);
    }
    await next();
  };
}

export type OrderAction = 'read' | 'place' | 'cancel' | 'fulfill';

/** Role capability policy kept independent from database ownership checks. */
export function canPerformOrderAction(
  role: CampusRole,
  action: OrderAction,
  nextStatus?: string,
): boolean {
  if (action === 'read') return true;
  if (action === 'place') return role === 'staff';
  if (action === 'cancel') return role === 'staff' || role === 'administrator';
  if (action === 'fulfill') {
    return role === 'administrator' ||
      (role === 'supplier' && ['accepted', 'rejected', 'preparing', 'ready', 'completed'].includes(nextStatus ?? ''));
  }
  return false;
}

/**
 * Resource-level order policy. The route still enforces this same rule in
 * SQL, which prevents a caller from bypassing ownership by changing a URL.
 */
export function canAccessOrder(options: {
  role: CampusRole;
  clerkUserId: string;
  orderOwnerClerkUserId: string;
  supplierId: string | null;
  itemSupplierIds: readonly string[];
}): boolean {
  if (options.role === 'administrator') return true;
  if (options.role === 'staff') {
    return options.clerkUserId === options.orderOwnerClerkUserId;
  }
  if (options.role !== 'supplier' || !options.supplierId || options.itemSupplierIds.length === 0) {
    return false;
  }
  return options.itemSupplierIds.some((supplierId) => supplierId === options.supplierId);
}
