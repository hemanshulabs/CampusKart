export type SupplierOrganizationStatus = 'pending' | 'active' | 'suspended';

export function validateSupplierCreate(input: {
  name?: unknown;
  contactName?: unknown;
  contactEmail?: unknown;
  reason?: unknown;
}) {
  if (typeof input.name !== 'string' || input.name.trim().length < 2) {
    throw new Error('Supplier name must contain at least 2 characters');
  }
  if (input.contactName !== undefined && typeof input.contactName !== 'string') {
    throw new Error('contactName must be text');
  }
  if (input.contactEmail !== undefined && typeof input.contactEmail !== 'string') {
    throw new Error('contactEmail must be text');
  }
  if (typeof input.reason !== 'string' || input.reason.trim().length < 3) {
    throw new Error('A reason of at least 3 characters is required');
  }
  if (input.reason.trim().length > 500) throw new Error('reason is too long');
  return {
    name: input.name.trim(),
    contactName: typeof input.contactName === 'string'
        ? input.contactName.trim() || null
        : null,
    contactEmail: typeof input.contactEmail === 'string'
        ? input.contactEmail.trim() || null
        : null,
    reason: input.reason.trim(),
  };
}

export function validateSupplierStatusChange(input: {
  status?: unknown;
  reason?: unknown;
}) {
  if (input.status !== 'pending' && input.status !== 'active' && input.status !== 'suspended') {
    throw new Error('status must be pending, active, or suspended');
  }
  if (typeof input.reason !== 'string' || input.reason.trim().length < 3) {
    throw new Error('A reason of at least 3 characters is required');
  }
  if (input.reason.trim().length > 500) throw new Error('reason is too long');
  return { status: input.status as SupplierOrganizationStatus, reason: input.reason.trim() };
}
