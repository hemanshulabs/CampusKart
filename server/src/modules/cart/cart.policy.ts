export type CartPricingLine = {
  priceMinor: number;
  quantity: number;
};

export function cartSubtotalMinor(items: readonly CartPricingLine[]): number {
  return items.reduce((total, item) => total + item.priceMinor * item.quantity, 0);
}

export function validateCartQuantity(value: unknown): number | null {
  const quantity = Number(value);
  return Number.isInteger(quantity) && quantity >= 1 && quantity <= 99
      ? quantity
      : null;
}

export function hasSufficientStock(quantity: number, stockQuantity: number): boolean {
  return quantity <= stockQuantity;
}
