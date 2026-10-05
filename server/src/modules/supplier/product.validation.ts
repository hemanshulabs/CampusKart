export type SupplierProductInput = {
  name?: unknown;
  description?: unknown;
  categoryId?: unknown;
  priceMinor?: unknown;
  unit?: unknown;
  stockQuantity?: unknown;
  imageUrl?: unknown;
};

export type ValidatedSupplierProductInput = {
  name?: string;
  description?: string | null;
  categoryId?: string;
  priceMinor?: number;
  unit?: string;
  stockQuantity?: number;
  imageUrl?: string | null;
};

function optionalText(value: unknown, field: string, maxLength: number): string | null | undefined {
  if (value === undefined) return undefined;
  if (value === null && (field === 'description' || field === 'imageUrl')) return null;
  if (typeof value !== 'string') throw new Error(`${field} must be text`);
  const trimmed = value.trim();
  if (!trimmed && field !== 'description' && field !== 'imageUrl') {
    throw new Error(`${field} is required`);
  }
  if (trimmed.length > maxLength) throw new Error(`${field} is too long`);
  return trimmed || null;
}

function optionalNonNegativeInteger(value: unknown, field: string): number | undefined {
  if (value === undefined) return undefined;
  if (!Number.isInteger(value) || (value as number) < 0) {
    throw new Error(`${field} must be a non-negative integer`);
  }
  return value as number;
}

export function validateSupplierProductInput(
  input: SupplierProductInput,
  requireRequiredFields: boolean,
): ValidatedSupplierProductInput {
  const output: ValidatedSupplierProductInput = {
    name: optionalText(input.name, 'name', 120) ?? undefined,
    description: optionalText(input.description, 'description', 1000),
    categoryId: optionalText(input.categoryId, 'categoryId', 120) ?? undefined,
    priceMinor: optionalNonNegativeInteger(input.priceMinor, 'priceMinor'),
    unit: optionalText(input.unit, 'unit', 40) ?? undefined,
    stockQuantity: optionalNonNegativeInteger(input.stockQuantity, 'stockQuantity'),
    imageUrl: optionalText(input.imageUrl, 'imageUrl', 1000),
  };

  if (requireRequiredFields &&
      (!output.name || !output.categoryId || output.priceMinor === undefined ||
       !output.unit || output.stockQuantity === undefined)) {
    throw new Error('name, categoryId, priceMinor, unit, and stockQuantity are required');
  }
  if (!requireRequiredFields && Object.values(output).every((value) => value === undefined)) {
    throw new Error('At least one product field is required');
  }
  return Object.fromEntries(
    Object.entries(output).filter(([, value]) => value !== undefined),
  ) as ValidatedSupplierProductInput;
}
