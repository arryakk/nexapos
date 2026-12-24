import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/local_database.dart';
import '../models/profile.dart';
import '../models/store.dart';
import 'supabase_service.dart';

class ProfileService {
  SupabaseClient get _client => SupabaseService.client;

  Future<ProfileModel> getMyProfile() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Belum login');
    final data = await _client.from('profiles').select().eq('id', uid).single();
    return ProfileModel.fromJson(data);
  }

  Future<ProfileModel> updateMyProfile({
    required String fullName,
    required String phone,
    String? avatarUrl,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Belum login');

    final updates = <String, dynamic>{
      'full_name': fullName.trim(),
      'phone': phone.trim(),
      'avatar_url': ?avatarUrl,
    };

    final data = await _client
        .from('profiles')
        .update(updates)
        .eq('id', uid)
        .select()
        .single();

    return ProfileModel.fromJson(data);
  }

  Future<StoreModel?> getStoreById(String storeId) async {
    try {
      final data = await _client
          .from('stores')
          .select()
          .eq('id', storeId)
          .maybeSingle();
      if (data == null) return null;
      await LocalDatabase.instance.cacheStorePayload(storeId, data);
      return StoreModel.fromJson(data);
    } catch (_) {
      final cached = await LocalDatabase.instance.getCachedStorePayload(storeId);
      if (cached != null) return StoreModel.fromJson(cached);
      rethrow;
    }
  }

  Future<StoreModel> updateStore(StoreModel store) async {
    final data = await _client
        .from('stores')
        .update({
          'store_name': store.storeName,
          'store_address': store.storeAddress,
          'phone': store.phone,
          'owner_name': store.ownerName,
          'initial_investment': store.initialInvestment,
          'show_cost_price': store.showCostPrice,
          'show_selling_options': store.showSellingOptions,
          'enable_barang': store.enableBarang,
          'enable_jasa': store.enableJasa,
          'enable_makanan': store.enableMakanan,
        })
        .eq('id', store.id)
        .select()
        .single();

    await LocalDatabase.instance.cacheStorePayload(store.id, data);
    return StoreModel.fromJson(data);
  }

  /// List active stores for Customer browsing / starting chat.
  Future<List<StoreModel>> listAvailableStores() async {
    final rows = await _client
        .from('stores')
        .select()
        .order('store_name', ascending: true);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(StoreModel.fromJson)
        .toList();
  }
}
