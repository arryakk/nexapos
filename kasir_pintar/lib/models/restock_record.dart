class RestockRecordModel {
  final String id;
  final String storeId;
  final String? productId;
  final String productName;
  final String? staffId;
  final double quantity;
  final double? totalWeight;
  final int? numItems;
  final double purchasePrice; // unitCost
  final double totalCost;
  final double newSellingPrice;
  final double profitPercentage;
  final String? note;
  final DateTime createdAt;

  const RestockRecordModel({
    required this.id,
    required this.storeId,
    this.productId,
    required this.productName,
    this.staffId,
    required this.quantity,
    this.totalWeight,
    this.numItems,
    required this.purchasePrice,
    required this.totalCost,
    required this.newSellingPrice,
    required this.profitPercentage,
    this.note,
    required this.createdAt,
  });

  factory RestockRecordModel.fromJson(Map<String, dynamic> json) {
    return RestockRecordModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      productId: json['product_id']?.toString(),
      productName: json['product_name']?.toString() ?? '',
      staffId: json['staff_id']?.toString(),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      totalWeight: (json['total_weight'] as num?)?.toDouble(),
      numItems: (json['num_items'] as num?)?.toInt(),
      purchasePrice: (json['purchase_price'] as num?)?.toDouble() ?? 0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0,
      newSellingPrice: (json['new_selling_price'] as num?)?.toDouble() ?? 0,
      profitPercentage: (json['profit_percentage'] as num?)?.toDouble() ?? 0,
      note: json['note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'product_id': productId,
        'product_name': productName,
        'staff_id': staffId,
        'quantity': quantity,
        'total_weight': totalWeight,
        'num_items': numItems,
        'purchase_price': purchasePrice,
        'total_cost': totalCost,
        'new_selling_price': newSellingPrice,
        'profit_percentage': profitPercentage,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };
}
