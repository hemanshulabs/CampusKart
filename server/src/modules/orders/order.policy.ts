export const orderStatuses = [
  'placed',
  'accepted',
  'preparing',
  'ready',
  'completed',
  'cancelled',
  'rejected',
] as const;

export type OrderStatus = (typeof orderStatuses)[number];

const allowedTransitions: Record<OrderStatus, readonly OrderStatus[]> = {
  placed: ['accepted', 'rejected', 'cancelled'],
  accepted: ['preparing', 'cancelled'],
  preparing: ['ready', 'cancelled'],
  ready: ['completed', 'cancelled'],
  completed: [],
  cancelled: [],
  rejected: [],
};

export function isOrderStatus(value: string): value is OrderStatus {
  return (orderStatuses as readonly string[]).includes(value);
}

export function canTransitionOrder(
  currentStatus: string,
  nextStatus: string,
): boolean {
  return isOrderStatus(currentStatus) &&
      isOrderStatus(nextStatus) &&
      allowedTransitions[currentStatus].includes(nextStatus);
}

export function isValidIdempotencyKey(value: unknown): value is string {
  return typeof value === 'string' &&
      value.trim().length >= 16 &&
      value.trim().length <= 128;
}
