class StoreModel {
  final String id;
  final String storeName;
  final String storeAddress;
  final String phone;
  final String? ownerId;
  final String ownerName;
  final double initialInvestment;
  final bool showCostPrice;
  final bool showSellingOptions;
  final bool enableBarang;
  final bool enableJasa;
  final bool enableMakanan;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const StoreModel({
    required this.id,
    required this.storeName,
    required this.storeAddress,
    required this.phone,
    this.ownerId,
    this.ownerName = '',
    this.initialInvestment = 0,
    this.showCostPrice = false,
    this.showSellingOptions = false,
    this.enableBarang = true,
    this.enableJasa = true,
    this.enableMakanan = true,
    this.createdAt,
    this.updatedAt,
  });

  factory StoreModel.fromJson(Map<String, dynamic> json) {
    return StoreModel(
      id: json['id']?.toString() ?? '',
      storeName: json['store_name']?.toString() ?? '',
      storeAddress: json['store_address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      ownerId: json['owner_id']?.toString(),
      ownerName: json['owner_name']?.toString() ?? '',
      initialInvestment: (json['initial_investment'] as num?)?.toDouble() ?? 0,
      showCostPrice: json['show_cost_price'] == true,
      showSellingOptions: json['show_selling_options'] == true,
      enableBarang: json['enable_barang'] ?? true,
      enableJasa: json['enable_jasa'] ?? true,
      enableMakanan: json['enable_makanan'] ?? true,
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
        'store_name': storeName,
        'store_address': storeAddress,
        'phone': phone,
        'owner_id': ownerId,
        'owner_name': ownerName,
        'initial_investment': initialInvestment,
        'show_cost_price': showCostPrice,
        'show_selling_options': showSellingOptions,
        'enable_barang': enableBarang,
        'enable_jasa': enableJasa,
        'enable_makanan': enableMakanan,
      };

  StoreModel copyWith({
    String? storeName,
    String? storeAddress,
    String? phone,
    String? ownerName,
    double? initialInvestment,
    bool? showCostPrice,
    bool? showSellingOptions,
    bool? enableBarang,
    bool? enableJasa,
    bool? enableMakanan,
  }) {
    return StoreModel(
      id: id,
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      phone: phone ?? this.phone,
      ownerId: ownerId,
      ownerName: ownerName ?? this.ownerName,
      initialInvestment: initialInvestment ?? this.initialInvestment,
      showCostPrice: showCostPrice ?? this.showCostPrice,
      showSellingOptions: showSellingOptions ?? this.showSellingOptions,
      enableBarang: enableBarang ?? this.enableBarang,
      enableJasa: enableJasa ?? this.enableJasa,
      enableMakanan: enableMakanan ?? this.enableMakanan,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
