/// The supplier UI only offers these transitions; the server still authorizes
/// the supplier, verifies item assignment, and validates the current state.
String? nextSupplierOrderStatus(String status) => switch (status) {
  'placed' => 'accepted',
  'ready' => 'completed',
  'accepted' => 'preparing',
  'preparing' => 'ready',
  _ => null,
};

int? parseSupplierPriceMinor(String value) {
  final normalized = value.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
  final parts = normalized.split('.');
  final whole = int.tryParse(parts.first);
  if (whole == null) return null;
  final fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
  return whole * 100 + int.parse(fraction);
}

class SupplierProductDraft {
  const SupplierProductDraft({
    required this.name,
    required this.categoryId,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    this.description,
    this.imageUrl,
  });

  final String name;
  final String categoryId;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final String? description;
  final String? imageUrl;
}
