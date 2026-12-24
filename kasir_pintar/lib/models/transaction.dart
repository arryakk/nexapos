import 'transaction_item.dart';

class TransactionModel {
  final String id;
  final String storeId;
  final String? cashierId;
  final String cashierName;
  final String? customerId;
  final String? customerName;
  final String transactionNumber;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final double paymentAmount;
  final double changeAmount;
  final String paymentMethod; // cash, qris, cod
  final String transactionStatus; // completed, pending, cancelled
  final String? transactionNote;
  final String? qrisProofUrl;
  final String orderType; // dine-in, delivery
  final String? driverId;
  final String? driverName;
  final String? deliveryAddress;
  final String? deliveryPhone;
  final String? deliveryStatus; // pending, on_the_way, delivered, cancelled
  final String orderSource; // pos, customer
  final List<TransactionItemModel> items;
  final List<Map<String, dynamic>> returnedItems;
  final DateTime createdAt;
  final bool isPendingSync;

  const TransactionModel({
    required this.id,
    required this.storeId,
    this.cashierId,
    this.cashierName = '',
    this.customerId,
    this.customerName,
    required this.transactionNumber,
    required this.subtotal,
    this.discount = 0,
    this.deliveryFee = 0,
    required this.total,
    required this.paymentAmount,
    this.changeAmount = 0,
    required this.paymentMethod,
    this.transactionStatus = 'completed',
    this.transactionNote,
    this.qrisProofUrl,
    this.orderType = 'dine-in',
    this.driverId,
    this.driverName,
    this.deliveryAddress,
    this.deliveryPhone,
    this.deliveryStatus,
    this.orderSource = 'pos',
    this.items = const [],
    this.returnedItems = const [],
    required this.createdAt,
    this.isPendingSync = false,
  });

  double get productPromoTotal => items.fold<double>(
        0,
        (sum, item) => sum + ((item.originalPrice - item.price) * item.quantity),
      );

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['transaction_items'] ?? json['items'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map<String, dynamic>>()
            .map(TransactionItemModel.fromJson)
            .toList()
        : <TransactionItemModel>[];

    final rawReturned = json['returned_items'];
    final parsedReturned = rawReturned is List
        ? rawReturned.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      cashierId: json['cashier_id']?.toString(),
      cashierName: json['cashier_name']?.toString() ?? '',
      customerId: json['customer_id']?.toString(),
      customerName: json['customer_name']?.toString(),
      transactionNumber: json['transaction_number']?.toString() ?? '',
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      paymentAmount: (json['payment_amount'] as num?)?.toDouble() ?? 0,
      changeAmount: (json['change_amount'] as num?)?.toDouble() ?? 0,
      paymentMethod: json['payment_method']?.toString() ?? 'cash',
      transactionStatus: json['transaction_status']?.toString() ?? 'completed',
      transactionNote: json['transaction_note']?.toString(),
      qrisProofUrl: json['qris_proof_url']?.toString(),
      orderType: json['order_type']?.toString() ?? 'dine-in',
      driverId: json['driver_id']?.toString(),
      driverName: json['driver_name']?.toString(),
      deliveryAddress: json['delivery_address']?.toString(),
      deliveryPhone: json['delivery_phone']?.toString(),
      deliveryStatus: json['delivery_status']?.toString(),
      orderSource: json['order_source']?.toString() ?? 'pos',
      items: parsedItems,
      returnedItems: parsedReturned,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isPendingSync: json['is_pending_sync'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'cashier_id': cashierId,
        'cashier_name': cashierName,
        'customer_id': customerId,
        'customer_name': customerName,
        'transaction_number': transactionNumber,
        'subtotal': subtotal,
        'discount': discount,
        'delivery_fee': deliveryFee,
        'total': total,
        'payment_amount': paymentAmount,
        'change_amount': changeAmount,
        'payment_method': paymentMethod,
        'transaction_status': transactionStatus,
        'transaction_note': transactionNote,
        'qris_proof_url': qrisProofUrl,
        'order_type': orderType,
        'driver_id': driverId,
        'driver_name': driverName,
        'delivery_address': deliveryAddress,
        'delivery_phone': deliveryPhone,
        'delivery_status': deliveryStatus,
        'items': items.map((e) => e.toJson()).toList(),
        'returned_items': returnedItems,
        'created_at': createdAt.toIso8601String(),
      };
}
