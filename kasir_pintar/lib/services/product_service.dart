import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/local_database.dart';
import '../models/product.dart';
import 'supabase_service.dart';

class ProductService {
  SupabaseClient get _client => SupabaseService.client;

  Future<List<ProductModel>> fetchProducts(
    String storeId, {
    bool isOnline = true,
  }) async {
    if (!isOnline) {
      return LocalDatabase.instance.getCachedProducts(storeId);
    }

    try {
      final rows = await _client
          .from('products')
          .select()
          .eq('store_id', storeId)
          .eq('is_active', true)
          .order('product_name', ascending: true);

      final list = (rows as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();

      await LocalDatabase.instance.cacheProducts(storeId, list);
      return list;
    } catch (_) {
      final cached = await LocalDatabase.instance.getCachedProducts(storeId);
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  /// Fetch public/catalog products for Customers browsing a specific store.
  Future<List<ProductModel>> fetchStoreCatalogForCustomer(String storeId) async {
    final rows = await _client
        .from('products')
        .select()
        .eq('store_id', storeId)
        .eq('is_active', true)
        .order('product_name', ascending: true);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    final payload = product.toJson()..remove('id');
    final data = await _client
        .from('products')
        .insert(payload)
        .select()
        .single();
    return ProductModel.fromJson(data);
  }

  Future<ProductModel> updateProduct(ProductModel product) async {
    final payload = product.toJson()..remove('id')..remove('store_id');
    final data = await _client
        .from('products')
        .update(payload)
        .eq('id', product.id)
        .eq('store_id', product.storeId)
        .select()
        .single();
    return ProductModel.fromJson(data);
  }

  Future<void> deleteProduct({
    required String productId,
    required String storeId,
  }) async {
    await _client
        .from('products')
        .update({'is_active': false})
        .eq('id', productId)
        .eq('store_id', storeId);
  }
}
