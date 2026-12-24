class DriverModel {
  final String id;
  final String? userId;
  final String storeId;
  final String driverName;
  final String phone;
  final bool isActive;
  final DateTime? createdAt;

  const DriverModel({
    required this.id,
    this.userId,
    required this.storeId,
    required this.driverName,
    this.phone = '',
    this.isActive = true,
    this.createdAt,
  });

  factory DriverModel.fromJson(Map<String, dynamic> json) {
    return DriverModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString(),
      storeId: json['store_id']?.toString() ?? '',
      driverName: json['driver_name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'store_id': storeId,
        'driver_name': driverName,
        'phone': phone,
        'is_active': isActive,
      };
}
