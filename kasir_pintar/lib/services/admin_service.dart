import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/discrepancy.dart';
import '../models/operational_cost.dart';
import '../models/restock_record.dart';
import 'supabase_service.dart';

class AdminService {
  SupabaseClient get _client => SupabaseService.client;

  // --- Restock ---
  Future<List<RestockRecordModel>> fetchRestockRecords(String storeId) async {
    final rows = await _client
        .from('restock_records')
        .select()
        .eq('store_id', storeId)
        .order('created_at', ascending: false);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(RestockRecordModel.fromJson)
        .toList();
  }

  Future<String> recordRestock({
    required String storeId,
    required String productId,
    required double quantity,
    double? totalWeight,
    int? numItems,
    required double totalCost,
    required double newSellingPrice,
    String note = '',
  }) async {
    final res = await _client.rpc(
      'record_restock',
      params: {
        'p_store_id': storeId,
        'p_product_id': productId,
        'p_quantity': quantity,
        'p_total_weight': totalWeight,
        'p_num_items': numItems,
        'p_total_cost': totalCost,
        'p_new_selling_price': newSellingPrice,
        'p_note': note,
      },
    );
    return res.toString();
  }

  // --- Operational Costs ---
  Future<List<OperationalCostModel>> fetchOperationalCosts(String storeId) async {
    final rows = await _client
        .from('operational_costs')
        .select()
        .eq('store_id', storeId)
        .order('cost_date', ascending: false);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(OperationalCostModel.fromJson)
        .toList();
  }

  Future<OperationalCostModel> saveOperationalCost({
    String? id,
    required String storeId,
    required String costName,
    required double amount,
    String? description,
    required String personInCharge,
    required String picType,
    String? receiptImageUrl,
    required DateTime costDate,
  }) async {
    final payload = {
      'store_id': storeId,
      'created_by': _client.auth.currentUser?.id,
      'cost_name': costName.trim(),
      'amount': amount,
      'description': description?.trim(),
      'person_in_charge': personInCharge.trim(),
      'pic_type': picType,
      'receipt_image_url': receiptImageUrl,
      'cost_date': costDate.toIso8601String().split('T').first,
    };

    if (id != null && id.isNotEmpty) {
      final data = await _client
          .from('operational_costs')
          .update(payload)
          .eq('id', id)
          .eq('store_id', storeId)
          .select()
          .single();
      return OperationalCostModel.fromJson(data);
    }

    final data = await _client
        .from('operational_costs')
        .insert(payload)
        .select()
        .single();
    return OperationalCostModel.fromJson(data);
  }

  Future<void> deleteOperationalCost(String id, String storeId) async {
    await _client
        .from('operational_costs')
        .delete()
        .eq('id', id)
        .eq('store_id', storeId);
  }

  // --- Cashier Discrepancies ---
  Future<List<DiscrepancyModel>> fetchDiscrepancies(String storeId) async {
    final rows = await _client
        .from('discrepancies')
        .select()
        .eq('store_id', storeId)
        .order('discrepancy_date', ascending: false);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(DiscrepancyModel.fromJson)
        .toList();
  }

  Future<DiscrepancyModel> saveDiscrepancy({
    String? id,
    required String storeId,
    String? cashierId,
    double expectedAmount = 0,
    double actualAmount = 0,
    required double difference,
    required String note,
    required DateTime discrepancyDate,
  }) async {
    final payload = {
      'store_id': storeId,
      'cashier_id': cashierId,
      'expected_amount': expectedAmount,
      'actual_amount': actualAmount,
      'difference': difference,
      'note': note.trim(),
      'discrepancy_date': discrepancyDate.toIso8601String().split('T').first,
    };

    if (id != null && id.isNotEmpty) {
      final data = await _client
          .from('discrepancies')
          .update(payload)
          .eq('id', id)
          .eq('store_id', storeId)
          .select()
          .single();
      return DiscrepancyModel.fromJson(data);
    }

    final data = await _client
        .from('discrepancies')
        .insert(payload)
        .select()
        .single();
    return DiscrepancyModel.fromJson(data);
  }

  Future<void> deleteDiscrepancy(String id, String storeId) async {
    await _client
        .from('discrepancies')
        .delete()
        .eq('id', id)
        .eq('store_id', storeId);
  }

  // --- Danger Zone (Owner only via RLS) ---
  Future<void> clearStoreTransactions(String storeId) async {
    await _client.from('transactions').delete().eq('store_id', storeId);
  }
}
