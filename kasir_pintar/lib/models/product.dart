import '../core/utils/formatters.dart';

class ProductModel {
  final String id;
  final String storeId;
  final String productName;
  final String? barcode;
  final String category; // barang, jasa, makanan
  final double purchasePrice; // Harga beli / modal
  final double sellingPrice;
  final double stock;
  final double minimumStock;
  final String unit; // pcs, box, kg, karung, porsi, jam, hari
  final bool sellInGram;
  final bool isRental;
  final String? rentalPeriodUnit; // hour, day
  final bool rentalRequirePhone;
  final double discountPercentage;
  final DateTime? discountValidUntil;
  final String? imageUrl;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProductModel({
    required this.id,
    required this.storeId,
    required this.productName,
    this.barcode,
    this.category = 'barang',
    this.purchasePrice = 0,
    required this.sellingPrice,
    this.stock = 0,
    this.minimumStock = 0,
    this.unit = 'pcs',
    this.sellInGram = false,
    this.isRental = false,
    this.rentalPeriodUnit,
    this.rentalRequirePhone = false,
    this.discountPercentage = 0,
    this.discountValidUntil,
    this.imageUrl,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  double get effectivePrice => Formatters.calculateDiscountedPrice(
        sellingPrice,
        discountPercentage: discountPercentage,
        validUntil: discountValidUntil,
      );

  bool get hasActiveDiscount => effectivePrice < sellingPrice;

  bool get isStockTracked => category == 'barang';

  bool get isLowStock => isStockTracked && minimumStock > 0 && stock <= minimumStock;

  bool get isOutOfStock => isStockTracked && stock <= 0;

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value == null) return 0;
    return double.tryParse(value.toString()) ?? 0;
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      productName: json['product_name']?.toString() ?? '',
      barcode: json['barcode']?.toString(),
      category: json['category']?.toString() ?? 'barang',
      purchasePrice: _parseDouble(json['purchase_price']),
      sellingPrice: _parseDouble(json['selling_price']),
      stock: (json['stock'] as num?)?.toDouble() ?? 0,
      minimumStock: (json['minimum_stock'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? 'pcs',
      sellInGram: json['sell_in_gram'] == true || json['sell_in_gram'] == 1,
      isRental: json['is_rental'] == true || json['is_rental'] == 1,
      rentalPeriodUnit: json['rental_period_unit']?.toString(),
      rentalRequirePhone:
          json['rental_require_phone'] == true || json['rental_require_phone'] == 1,
      discountPercentage: (json['discount_percentage'] as num?)?.toDouble() ?? 0,
      discountValidUntil: json['discount_valid_until'] != null
          ? DateTime.tryParse(json['discount_valid_until'].toString())
          : null,
      imageUrl: json['image_url']?.toString(),
      isActive: json['is_active'] == null
          ? true
          : (json['is_active'] == true || json['is_active'] == 1),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'product_name': productName,
        'barcode': barcode,
        'category': category,
        'purchase_price': purchasePrice,
        'selling_price': sellingPrice,
        'stock': stock,
        'minimum_stock': minimumStock,
        'unit': unit,
        'sell_in_gram': sellInGram,
        'is_rental': isRental,
        'rental_period_unit': rentalPeriodUnit,
        'rental_require_phone': rentalRequirePhone,
        'discount_percentage': discountPercentage,
        'discount_valid_until': discountValidUntil?.toIso8601String().split('T').first,
        'image_url': imageUrl,
        'is_active': isActive,
      };

  Map<String, dynamic> toSqliteMap() => {
        'id': id,
        'store_id': storeId,
        'product_name': productName,
        'barcode': barcode,
        'category': category,
        'purchase_price': purchasePrice,
        'selling_price': sellingPrice,
        'stock': stock,
        'minimum_stock': minimumStock,
        'unit': unit,
        'sell_in_gram': sellInGram ? 1 : 0,
        'is_rental': isRental ? 1 : 0,
        'rental_period_unit': rentalPeriodUnit,
        'rental_require_phone': rentalRequirePhone ? 1 : 0,
        'discount_percentage': discountPercentage,
        'discount_valid_until': discountValidUntil?.toIso8601String().split('T').first,
        'image_url': imageUrl,
        'is_active': isActive ? 1 : 0,
        'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
      };

  ProductModel copyWith({
    String? productName,
    String? barcode,
    String? category,
    double? purchasePrice,
    double? sellingPrice,
    double? stock,
    double? minimumStock,
    String? unit,
    bool? sellInGram,
    bool? isRental,
    String? rentalPeriodUnit,
    bool? rentalRequirePhone,
    double? discountPercentage,
    DateTime? discountValidUntil,
    String? imageUrl,
    bool? isActive,
  }) {
    return ProductModel(
      id: id,
      storeId: storeId,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      category: category ?? this.category,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      stock: stock ?? this.stock,
      minimumStock: minimumStock ?? this.minimumStock,
      unit: unit ?? this.unit,
      sellInGram: sellInGram ?? this.sellInGram,
      isRental: isRental ?? this.isRental,
      rentalPeriodUnit: rentalPeriodUnit ?? this.rentalPeriodUnit,
      rentalRequirePhone: rentalRequirePhone ?? this.rentalRequirePhone,
      discountPercentage: discountPercentage ?? this.discountPercentage,
      discountValidUntil: discountValidUntil ?? this.discountValidUntil,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
