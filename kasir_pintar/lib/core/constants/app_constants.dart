class AppConstants {
  AppConstants._();

  static const String appName = 'NexaPos';
  static const String appSubtitle = 'Sistem Kasir & Manajemen Toko Terpadu';
  static const String appVersion = '2.0.0';
  static const String developerName = 'I Putu Arya Dipta Yudistira';
  static const String developerCohort = 'TRPL-24';
  static const String developerProgram = 'Prodi TRPL Undiksha';
  static const List<String> developers = [
    '1. I Putu Arya Dipta Yudistira (2455011002)',
    '2. Putu Rangga Raditya Putra (2455011007)',
    '3. Didat Akmal Fatron (2455011012)',
  ];

  // User roles matching Supabase profiles.role CHECK constraint
  static const String roleOwner = 'owner';
  static const String roleAdmin = 'admin';
  static const String roleKasir = 'kasir';
  static const String roleDriver = 'driver';
  static const String rolePj = 'pj';
  static const String roleCustomer = 'customer';

  static const List<String> staffRoles = [
    roleAdmin,
    roleKasir,
    roleDriver,
    rolePj,
  ];

  static const List<String> productCategories = [
    'barang',
    'jasa',
    'makanan',
  ];

  static const List<String> productUnits = [
    'pcs',
    'box',
    'kg',
    'karung',
    'porsi',
    'jam',
    'hari',
  ];

  // Storage buckets
  static const String bucketAvatars = 'avatars';
  static const String bucketProductImages = 'product-images';
  static const String bucketReceiptProofs = 'receipt-proofs';
  static const String bucketChatAttachments = 'chat-attachments';

  // SharedPreferences keys (never store passwords or secrets!)
  static const String prefLastSyncAt = 'last_sync_at';
  static const String prefSelectedStoreId = 'selected_store_id';
}
