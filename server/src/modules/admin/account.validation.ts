export type ManagedRole = 'staff' | 'supplier' | 'administrator';
export type ManagedStatus = 'pending' | 'active' | 'suspended' | 'deactivated';

export function validateAccountChange(input: {
  role?: unknown;
  status?: unknown;
  supplierId?: unknown;
  reason?: unknown;
}) {
  if (input.role !== undefined &&
      input.role !== 'staff' && input.role !== 'supplier' && input.role !== 'administrator') {
    throw new Error('role must be staff, supplier, or administrator');
  }
  if (input.status !== undefined &&
      input.status !== 'pending' && input.status !== 'active' &&
      input.status !== 'suspended' && input.status !== 'deactivated') {
    throw new Error('status must be pending, active, suspended, or deactivated');
  }
  if (input.supplierId !== undefined && input.supplierId !== null && typeof input.supplierId !== 'string') {
    throw new Error('supplierId must be text or null');
  }
  if (typeof input.reason !== 'string' || input.reason.trim().length < 3) {
    throw new Error('A reason of at least 3 characters is required');
  }
  if (input.reason.trim().length > 500) throw new Error('reason is too long');
}
