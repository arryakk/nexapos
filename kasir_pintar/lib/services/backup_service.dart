import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_exception.dart';
import '../models/operational_cost.dart';
import '../models/product.dart';
import '../models/restock_record.dart';
import '../models/discrepancy.dart';
import '../models/store.dart';
import '../models/transaction.dart';
import 'supabase_service.dart';
import 'transaction_service.dart';

class BackupImportResult {
  final int importedProducts;
  final int importedTransactions;
  final int importedCosts;
  final int importedDiscrepancies;
  final int skippedDuplicates;

  const BackupImportResult({
    required this.importedProducts,
    required this.importedTransactions,
    required this.importedCosts,
    required this.importedDiscrepancies,
    required this.skippedDuplicates,
  });
}

/// Backup & Restore service.
/// Strictly excludes passwords, auth tokens, and service secrets.
class BackupService {
  SupabaseClient get _client => SupabaseService.client;
  final TransactionService _txService = TransactionService();

  Future<String> exportStoreBackupJson({
    required StoreModel store,
    required List<ProductModel> products,
    required List<TransactionModel> transactions,
    required List<RestockRecordModel> restockRecords,
    required List<OperationalCostModel> operationalCosts,
    required List<DiscrepancyModel> discrepancies,
  }) async {
    final payload = {
      'schema_version': 2,
      'app': 'kasir_pintar',
      'exported_at': DateTime.now().toIso8601String(),
      'store': {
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
      },
      'products': products.map((p) => p.toJson()).toList(),
      'transactions': transactions.map((t) => t.toJson()).toList(),
      'restock_records': restockRecords.map((r) => r.toJson()).toList(),
      'operational_costs': operationalCosts.map((c) => c.toJson()).toList(),
      'discrepancies': discrepancies.map((d) => d.toJson()).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates JSON structure & imports missing records into Supabase without duplicating.
  Future<BackupImportResult> importBackupJson({
    required String rawJson,
    required String targetStoreId,
    required List<ProductModel> existingProducts,
    required List<TransactionModel> existingTransactions,
  }) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw const AppException('Format file JSON backup tidak valid.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const AppException('Struktur JSON backup tidak dikenali.');
    }

    // Support both v2 cloud backup and legacy v1 localStorage JSON backup
    final isV2 = (decoded['app'] == 'kasir_pintar' || decoded['app'] == 'nexapos') &&
        decoded.containsKey('products');
    if (!isV2 && !decoded.containsKey('kasir_products')) {
      throw const AppException(
        'File JSON bukan backup NexaPos yang valid.',
      );
    }

    int importedProducts = 0;
    int importedTransactions = 0;
    int importedCosts = 0;
    int importedDiscrepancies = 0;
    int skippedDuplicates = 0;

    final existingProductNames = existingProducts
        .map((e) => e.productName.trim().toLowerCase())
        .toSet();
    final existingTxNumbers = existingTransactions
        .map((e) => e.transactionNumber.trim())
        .toSet();

    if (isV2) {
      final rawProducts = (decoded['products'] as List?) ?? [];
      final productNameToId = <String, String>{
        for (final p in existingProducts) p.productName.toLowerCase(): p.id,
      };

      for (final item in rawProducts.whereType<Map<String, dynamic>>()) {
        final name = (item['product_name'] ?? '').toString().trim();
        if (name.isEmpty || existingProductNames.contains(name.toLowerCase())) {
          skippedDuplicates++;
          continue;
        }
        final insertPayload = Map<String, dynamic>.from(item)
          ..remove('id')
          ..['store_id'] = targetStoreId;
        final created = await _client
            .from('products')
            .insert(insertPayload)
            .select()
            .single();
        productNameToId[name.toLowerCase()] = created['id'].toString();
        existingProductNames.add(name.toLowerCase());
        importedProducts++;
      }

      final rawTransactions = (decoded['transactions'] as List?) ?? [];
      for (final item in rawTransactions.whereType<Map<String, dynamic>>()) {
        final txNum = (item['transaction_number'] ?? '').toString().trim();
        if (txNum.isEmpty || existingTxNumbers.contains(txNum)) {
          skippedDuplicates++;
          continue;
        }
        final parsed = TransactionModel.fromJson({
          ...item,
          'store_id': targetStoreId,
        });
        await _txService.pushTransactionToSupabase(parsed);
        existingTxNumbers.add(txNum);
        importedTransactions++;
      }

      final rawCosts = (decoded['operational_costs'] as List?) ?? [];
      for (final item in rawCosts.whereType<Map<String, dynamic>>()) {
        final insertPayload = {
          'store_id': targetStoreId,
          'created_by': _client.auth.currentUser?.id,
          'cost_name': item['cost_name'] ?? 'Operasional',
          'amount': item['amount'] ?? 0,
          'description': item['description'],
          'person_in_charge': item['person_in_charge'] ?? '',
          'pic_type': item['pic_type'] ?? 'karyawan',
          'cost_date': item['cost_date'] ??
              DateTime.now().toIso8601String().split('T').first,
        };
        await _client.from('operational_costs').insert(insertPayload);
        importedCosts++;
      }

      final rawDiscs = (decoded['discrepancies'] as List?) ?? [];
      for (final item in rawDiscs.whereType<Map<String, dynamic>>()) {
        final insertPayload = {
          'store_id': targetStoreId,
          'difference': item['difference'] ?? 0,
          'note': item['note'] ?? '',
          'discrepancy_date': item['discrepancy_date'] ??
              DateTime.now().toIso8601String().split('T').first,
        };
        await _client.from('discrepancies').insert(insertPayload);
        importedDiscrepancies++;
      }
    } else {
      // Legacy localStorage JSON backup migration
      final productsJson = decoded['kasir_products'];
      if (productsJson is String) {
        final list = jsonDecode(productsJson) as List;
        for (final p in list.whereType<Map<String, dynamic>>()) {
          final name = (p['name'] ?? '').toString().trim();
          if (name.isEmpty || existingProductNames.contains(name.toLowerCase())) {
            skippedDuplicates++;
            continue;
          }
          await _client.from('products').insert({
            'store_id': targetStoreId,
            'product_name': name,
            'category': p['type'] ?? 'barang',
            'purchase_price': p['costPrice'] ?? 0,
            'selling_price': p['price'] ?? 0,
            'stock': p['stock'] ?? 0,
            'unit': p['unit'] ?? 'pcs',
            'sell_in_gram': p['sellInGram'] == true,
            'is_rental': p['isRental'] == true,
          });
          existingProductNames.add(name.toLowerCase());
          importedProducts++;
        }
      }
    }

    return BackupImportResult(
      importedProducts: importedProducts,
      importedTransactions: importedTransactions,
      importedCosts: importedCosts,
      importedDiscrepancies: importedDiscrepancies,
      skippedDuplicates: skippedDuplicates,
    );
  }
}
