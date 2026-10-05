class CampusAdminCatalogProduct {
  const CampusAdminCatalogProduct({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.supplierId,
    required this.priceMinor,
    required this.unit,
    required this.stockQuantity,
    required this.status,
    required this.isAvailable,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String categoryName;
  final String supplierId;
  final int priceMinor;
  final String unit;
  final int stockQuantity;
  final String status;
  final bool isAvailable;
  final DateTime updatedAt;

  factory CampusAdminCatalogProduct.fromJson(Map<String, dynamic> json) =>
      CampusAdminCatalogProduct(
        id: json['id'] as String,
        name: json['name'] as String,
        categoryName: json['categoryName'] as String,
        supplierId: json['supplierId'] as String,
        priceMinor: (json['priceMinor'] as num).toInt(),
        unit: json['unit'] as String,
        stockQuantity: (json['stockQuantity'] as num).toInt(),
        status: json['status'] as String,
        isAvailable: json['isAvailable'] as bool,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  String get formattedPrice => '₹${(priceMinor / 100).toStringAsFixed(2)}';
}

class CampusAdminCategory {
  const CampusAdminCategory({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final String name;
  final int sortOrder;
  final bool isActive;

  factory CampusAdminCategory.fromJson(Map<String, dynamic> json) =>
      CampusAdminCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        sortOrder: (json['sortOrder'] as num).toInt(),
        isActive: json['isActive'] as bool,
      );
}

class CampusCatalogHistoryEvent {
  const CampusCatalogHistoryEvent({
    required this.id,
    required this.action,
    required this.actorClerkUserId,
    required this.createdAt,
  });

  final String id;
  final String action;
  final String actorClerkUserId;
  final DateTime createdAt;

  factory CampusCatalogHistoryEvent.fromJson(Map<String, dynamic> json) =>
      CampusCatalogHistoryEvent(
        id: json['id'] as String,
        action: json['action'] as String,
        actorClerkUserId: json['actorClerkUserId'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
