class ProfileModel {
  final String id;
  final String fullName;
  final String email;
  final String role; // owner, admin, kasir, driver, pj, customer
  final String? storeId;
  final bool isActive;
  final String? avatarUrl;
  final String phone;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProfileModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.storeId,
    this.isActive = true,
    this.avatarUrl,
    this.phone = '',
    this.createdAt,
    this.updatedAt,
  });

  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'admin';
  bool get isKasir => role == 'kasir';
  bool get isDriver => role == 'driver';
  bool get isPj => role == 'pj';
  bool get isCustomer => role == 'customer';
  bool get canManageStore => role == 'owner' || role == 'admin';
  bool get canOperatePos => role == 'owner' || role == 'admin' || role == 'kasir';

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'customer',
      storeId: json['store_id']?.toString(),
      isActive: json['is_active'] ?? true,
      avatarUrl: json['avatar_url']?.toString(),
      phone: json['phone']?.toString() ?? '',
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
        'full_name': fullName,
        'email': email,
        'role': role,
        'store_id': storeId,
        'is_active': isActive,
        'avatar_url': avatarUrl,
        'phone': phone,
      };
}
