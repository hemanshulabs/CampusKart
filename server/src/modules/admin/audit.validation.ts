export const auditSources = ['all', 'access', 'catalog', 'order', 'payment', 'support'] as const;

export type AuditSource = (typeof auditSources)[number];

export function validateAuditQuery(input: {
  source?: string;
  query?: string;
  limit?: string;
}) {
  const source = input.source?.trim() || 'all';
  if (!(auditSources as readonly string[]).includes(source)) {
    throw new Error('Unknown audit source filter');
  }

  const query = input.query?.trim() ?? '';
  if (query.length > 80) {
    throw new Error('Search text must be 80 characters or fewer');
  }

  const requestedLimit = input.limit?.trim() ?? '';
  if (requestedLimit && !/^\d+$/.test(requestedLimit)) {
    throw new Error('limit must be a whole number');
  }
  const limit = requestedLimit ? Number(requestedLimit) : 50;
  if (limit < 1 || limit > 100) {
    throw new Error('limit must be between 1 and 100');
  }

  return { source: source as AuditSource, query, limit };
}
