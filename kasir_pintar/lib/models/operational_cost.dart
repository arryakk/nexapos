class OperationalCostModel {
  final String id;
  final String storeId;
  final String? createdBy;
  final String costName;
  final double amount;
  final String? description;
  final String personInCharge;
  final String picType; // karyawan, driver, pemilik
  final String? receiptImageUrl;
  final DateTime costDate;
  final DateTime createdAt;

  const OperationalCostModel({
    required this.id,
    required this.storeId,
    this.createdBy,
    required this.costName,
    required this.amount,
    this.description,
    this.personInCharge = '',
    this.picType = 'karyawan',
    this.receiptImageUrl,
    required this.costDate,
    required this.createdAt,
  });

  factory OperationalCostModel.fromJson(Map<String, dynamic> json) {
    return OperationalCostModel(
      id: json['id']?.toString() ?? '',
      storeId: json['store_id']?.toString() ?? '',
      createdBy: json['created_by']?.toString(),
      costName: json['cost_name']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      description: json['description']?.toString(),
      personInCharge: json['person_in_charge']?.toString() ?? '',
      picType: json['pic_type']?.toString() ?? 'karyawan',
      receiptImageUrl: json['receipt_image_url']?.toString(),
      costDate: json['cost_date'] != null
          ? DateTime.tryParse(json['cost_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'created_by': createdBy,
        'cost_name': costName,
        'amount': amount,
        'description': description,
        'person_in_charge': personInCharge,
        'pic_type': picType,
        'receipt_image_url': receiptImageUrl,
        'cost_date': costDate.toIso8601String().split('T').first,
        'created_at': createdAt.toIso8601String(),
      };
}
