class DiscrepancyModel {
  final String id;
  final String storeId;
  final String? cashierId;
  final double expectedAmount;
  final double actualAmount;
  final double difference; // positive = plus, negative = minus
  final String note;
  final DateTime discrepancyDate;
  final DateTime createdAt;

  const DiscrepancyModel({
    required this.id,
    required this.storeId,
    this.cashierId,
    this.expectedAmount = 0,
    this.actualAmount = 0,
    required this.difference,
    this.note = '',
    required this.discrepancyDate,
    required this.createdAt,
  });

  factory DiscrepancyModel.fromJson(Map<String, dynamic> json) {
    return DiscrepancyModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      cashierId: json['cashier_id']?.toString(),
      expectedAmount: (json['expected_amount'] as num?)?.toDouble() ?? 0,
      actualAmount: (json['actual_amount'] as num?)?.toDouble() ?? 0,
      difference: (json['difference'] as num?)?.toDouble() ?? 0,
      note: json['note']?.toString() ?? '',
      discrepancyDate: json['discrepancy_date'] != null
          ? DateTime.tryParse(json['discrepancy_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'cashier_id': cashierId,
        'expected_amount': expectedAmount,
        'actual_amount': actualAmount,
        'difference': difference,
        'note': note,
        'discrepancy_date': discrepancyDate.toIso8601String().split('T').first,
        'created_at': createdAt.toIso8601String(),
      };
}
