class StaffModel {
  final String id;
  final String? userId;
  final String storeId;
  final String employeeName;
  final String phone;
  final String position;
  final List<String> roles;
  final bool isActive;
  final DateTime? createdAt;

  const StaffModel({
    required this.id,
    this.userId,
    required this.storeId,
    required this.employeeName,
    this.phone = '',
    required this.position,
    this.roles = const ['kasir'],
    this.isActive = true,
    this.createdAt,
  });

  factory StaffModel.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    final parsedRoles = rawRoles is List
        ? rawRoles.map((e) => e.toString()).toList()
        : <String>[json['position']?.toString() ?? 'kasir'];

    return StaffModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString(),
      storeId: json['store_id']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      position: json['position']?.toString() ?? 'kasir',
      roles: parsedRoles,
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
        'employee_name': employeeName,
        'phone': phone,
        'position': position,
        'roles': roles,
        'is_active': isActive,
      };
}
