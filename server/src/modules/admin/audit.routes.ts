import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import type { AppEnv } from '../../types.js';
import { runtimeValue } from '../../types.js';
import { requireActiveCampusAccount } from '../auth/account.middleware.js';
import { requireCampusRole } from '../auth/authorization.middleware.js';
import { requireClerkSession } from '../auth/clerk.middleware.js';
import { validateAuditQuery } from './audit.validation.js';

const auditAdminRoutes = new Hono<AppEnv>();
auditAdminRoutes.use('*', requireClerkSession);
auditAdminRoutes.use('*', requireActiveCampusAccount);
auditAdminRoutes.use('*', requireCampusRole('administrator'));

type AuditRow = {
  id: string;
  source: 'access' | 'catalog' | 'order' | 'payment' | 'support';
  actor_clerk_user_id: string;
  actor_display_name: string | null;
  entity_type: string;
  entity_id: string;
  action: string;
  reason: string | null;
  changed_fields: unknown;
  created_at: string;
};

function redactAuditData(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(redactAuditData);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value as Record<string, unknown>).map(([key, child]) => [
      key,
      /password|secret|token|credential|card|cvv|pan/i.test(key) ? '[redacted]' : redactAuditData(child),
    ]));
  }
  return value;
}

function response(row: AuditRow) {
  return {
    id: row.id,
    source: row.source,
    actorClerkUserId: row.actor_clerk_user_id,
    actorDisplayName: row.actor_display_name,
    entityType: row.entity_type,
    entityId: row.entity_id,
    action: row.action,
    reason: row.reason,
    changedFields: redactAuditData(row.changed_fields),
    createdAt: row.created_at,
  };
}

auditAdminRoutes.get('/', async (context) => {
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) return context.json({ error: 'Database is not configured' }, 503);
  let filters: ReturnType<typeof validateAuditQuery>;
  try {
    filters = validateAuditQuery({
      source: context.req.query('source'),
      query: context.req.query('query'),
      limit: context.req.query('limit'),
    });
  } catch (error) {
    return context.json({ error: (error as Error).message }, 400);
  }

  const result = await queryDatabase<AuditRow>(databaseUrl, `
    WITH audit_events AS (
      SELECT e.id, CASE WHEN e.entity_type = 'support_request' THEN 'support' ELSE 'access' END AS source, e.actor_clerk_user_id, a.display_name AS actor_display_name,
             e.entity_type, e.entity_id, e.action, e.reason, e.changed_fields, e.created_at
      FROM access_audit_events e
      LEFT JOIN campus_accounts a ON a.clerk_user_id = e.actor_clerk_user_id
      UNION ALL
      SELECT e.id, 'catalog'::text AS source, e.actor_clerk_user_id, a.display_name AS actor_display_name,
             'catalog_product'::text, e.product_id, e.action, NULL::text, e.changed_fields, e.created_at
      FROM catalog_change_events e
      LEFT JOIN campus_accounts a ON a.clerk_user_id = e.actor_clerk_user_id
      UNION ALL
      SELECT e.id, 'order'::text AS source, e.actor_clerk_user_id, a.display_name AS actor_display_name,
             'order'::text, e.order_id, 'status_changed'::text, e.reason,
             jsonb_build_object('fromStatus', e.from_status, 'toStatus', e.to_status), e.created_at
      FROM order_status_events e
      LEFT JOIN campus_accounts a ON a.clerk_user_id = e.actor_clerk_user_id
      UNION ALL
      SELECT e.payment_id || ':' || e.status, 'payment'::text,
             'provider:razorpay-test'::text, 'Razorpay test provider'::text,
             'payment_record'::text, e.order_id, 'provider_payment_verified'::text,
             'Verified via Razorpay test API'::text,
             jsonb_build_object('status', e.status, 'providerPaymentId', e.payment_id), e.verified_at
      FROM provider_payment_events e
    )
    SELECT * FROM audit_events
    WHERE ($1 = 'all' OR source = $1)
      AND ($2 = '' OR concat_ws(' ', actor_clerk_user_id, actor_display_name, entity_type, entity_id, action, reason) ILIKE '%' || $2 || '%')
    ORDER BY created_at DESC
    LIMIT $3`, [filters.source, filters.query, filters.limit]);
  return context.json({ events: result.rows.map(response) });
});

export { auditAdminRoutes };
