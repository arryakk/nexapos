class RentalInfo {
  final String borrowerName;
  final String? borrowerPhone;
  final DateTime startDate;
  final DateTime endDate;
  final int duration;
  final String periodUnit; // hour, day

  const RentalInfo({
    required this.borrowerName,
    this.borrowerPhone,
    required this.startDate,
    required this.endDate,
    required this.duration,
    required this.periodUnit,
  });

  factory RentalInfo.fromJson(Map<String, dynamic> json) {
    return RentalInfo(
      borrowerName: json['borrowerName']?.toString() ?? '',
      borrowerPhone: json['borrowerPhone']?.toString(),
      startDate: DateTime.tryParse(json['startDate']?.toString() ?? '') ?? DateTime.now(),
      endDate: DateTime.tryParse(json['endDate']?.toString() ?? '') ?? DateTime.now(),
      duration: (json['duration'] as num?)?.toInt() ?? 1,
      periodUnit: json['periodUnit']?.toString() ?? 'day',
    );
  }

  Map<String, dynamic> toJson() => {
        'borrowerName': borrowerName,
        'borrowerPhone': borrowerPhone,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'duration': duration,
        'periodUnit': periodUnit,
      };
}

class TransactionItemModel {
  final String id;
  final String transactionId;
  final String? productId;
  final String productName;
  final String productCategory;
  final String unit;
  final double quantity;
  final double originalPrice;
  final double price;
  final double costPrice;
  final double subtotal;
  final RentalInfo? rentalInfo;
  final double returnedQuantity;
  final double refundAmount;

  const TransactionItemModel({
    required this.id,
    this.transactionId = '',
    this.productId,
    required this.productName,
    this.productCategory = 'barang',
    this.unit = 'pcs',
    required this.quantity,
    required this.originalPrice,
    required this.price,
    this.costPrice = 0,
    required this.subtotal,
    this.rentalInfo,
    this.returnedQuantity = 0,
    this.refundAmount = 0,
  });

  double get availableForReturn =>
      (quantity - returnedQuantity).clamp(0, quantity).toDouble();

  factory TransactionItemModel.fromJson(Map<String, dynamic> json) {
    return TransactionItemModel(
      id: json['id']?.toString() ?? '',
      transactionId: json['transaction_id']?.toString() ?? '',
      productId: json['product_id']?.toString(),
      productName: json['product_name']?.toString() ?? '',
      productCategory: json['product_category']?.toString() ?? 'barang',
      unit: json['unit']?.toString() ?? 'pcs',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      originalPrice: (json['original_price'] as num?)?.toDouble() ??
          (json['price'] as num?)?.toDouble() ??
          0,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      costPrice: (json['cost_price'] as num?)?.toDouble() ?? 0,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      rentalInfo: json['rental_info'] is Map<String, dynamic>
          ? RentalInfo.fromJson(json['rental_info'] as Map<String, dynamic>)
          : null,
      returnedQuantity: (json['returned_quantity'] as num?)?.toDouble() ?? 0,
      refundAmount: (json['refund_amount'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'transaction_id': transactionId,
        'product_id': productId,
        'product_name': productName,
        'product_category': productCategory,
        'unit': unit,
        'quantity': quantity,
        'original_price': originalPrice,
        'price': price,
        'cost_price': costPrice,
        'subtotal': subtotal,
        'rental_info': rentalInfo?.toJson(),
        'returned_quantity': returnedQuantity,
        'refund_amount': refundAmount,
      };
}
