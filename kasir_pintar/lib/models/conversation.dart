class ConversationModel {
  final String id;
  final String storeId;
  final String customerId;
  final String? cashierId;
  final String status; // open, closed
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined metadata (optional)
  final String? storeName;
  final String? customerName;
  final String? cashierName;
  final int unreadCount;

  const ConversationModel({
    required this.id,
    required this.storeId,
    required this.customerId,
    this.cashierId,
    this.status = 'open',
    this.lastMessage,
    this.lastMessageAt,
    required this.createdAt,
    required this.updatedAt,
    this.storeName,
    this.customerName,
    this.cashierName,
    this.unreadCount = 0,
  });

  bool get isOpen => status == 'open';

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final storeObj = json['stores'];
    final customerObj = json['customer'];
    final cashierObj = json['cashier'];

    return ConversationModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      customerId: json['customer_id']?.toString() ?? '',
      cashierId: json['cashier_id']?.toString(),
      status: json['status']?.toString() ?? 'open',
      lastMessage: json['last_message']?.toString(),
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.tryParse(json['last_message_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      storeName: storeObj is Map ? storeObj['store_name']?.toString() : json['store_name']?.toString(),
      customerName: customerObj is Map ? customerObj['full_name']?.toString() : json['customer_name']?.toString(),
      cashierName: cashierObj is Map ? cashierObj['full_name']?.toString() : json['cashier_name']?.toString(),
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
    );
  }

  ConversationModel copyWith({
    String? cashierId,
    String? status,
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ConversationModel(
      id: id,
      storeId: storeId,
      customerId: customerId,
      cashierId: cashierId ?? this.cashierId,
      status: status ?? this.status,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      storeName: storeName,
      customerName: customerName,
      cashierName: cashierName,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
