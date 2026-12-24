import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../database/local_database.dart';
import '../models/transaction.dart';
import 'supabase_service.dart';
import 'transaction_service.dart';

class SyncResult {
  final int syncedCount;
  final int failedCount;
  final List<String> errors;

  const SyncResult({
    required this.syncedCount,
    required this.failedCount,
    required this.errors,
  });
}

class SyncService {
  final TransactionService _txService = TransactionService();
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  Future<bool> checkIsOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  void startConnectivityListener(void Function(bool isOnline) onStatusChanged) {
    _connSub?.cancel();
    _connSub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      onStatusChanged(online);
    });
  }

  void dispose() {
    _connSub?.cancel();
    _connSub = null;
  }

  Future<int> getPendingCount(String storeId) =>
      LocalDatabase.instance.getPendingQueueCount(storeId);

  Future<SyncResult> syncQueuedTransactions(String storeId) async {
    if (!SupabaseService.isInitialized) {
      return const SyncResult(syncedCount: 0, failedCount: 0, errors: []);
    }

    final online = await checkIsOnline();
    if (!online) {
      return const SyncResult(
        syncedCount: 0,
        failedCount: 0,
        errors: ['Perangkat sedang offline.'],
      );
    }

    final queued = await LocalDatabase.instance.getQueuedTransactions(storeId);
    int synced = 0;
    int failed = 0;
    final errors = <String>[];

    for (final row in queued) {
      final id = row['id'].toString();
      try {
        final payload =
            jsonDecode(row['payload'] as String) as Map<String, dynamic>;
        final tx = TransactionModel.fromJson(payload);
        await _txService.pushTransactionToSupabase(tx);
        await LocalDatabase.instance.markQueueSynced(id);
        synced++;
      } catch (e) {
        failed++;
        final msg = e.toString();
        errors.add(msg);
        await LocalDatabase.instance.markQueueFailed(id, msg);
      }
    }

    if (synced > 0) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppConstants.prefLastSyncAt,
        DateTime.now().toIso8601String(),
      );
    }

    return SyncResult(syncedCount: synced, failedCount: failed, errors: errors);
  }
}
