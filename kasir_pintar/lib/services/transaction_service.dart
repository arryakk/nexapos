import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../database/local_database.dart';
import '../models/driver.dart';
import '../models/transaction.dart';
import 'supabase_service.dart';

class CustomerOrderResult {
  final String transactionId;
  final String transactionNumber;
  final String conversationId;
  final double total;

  const CustomerOrderResult({
    required this.transactionId,
    required this.transactionNumber,
    required this.conversationId,
    required this.total,
  });
}

class TransactionService {
  static const _uuid = Uuid();
  SupabaseClient get _client => SupabaseService.client;

  /// Creates a transaction atomically on backend, or queues in SQLite if offline/unreachable.
  Future<TransactionModel> submitTransaction({
    required TransactionModel draft,
    required bool isOnline,
  }) async {
    final txNumber = draft.transactionNumber.isEmpty
        ? 'TRX-${DateTime.now().millisecondsSinceEpoch}-${_uuid.v4().substring(0, 6).toUpperCase()}'
        : draft.transactionNumber;

    final prepared = TransactionModel(
      id: draft.id.isEmpty ? _uuid.v4() : draft.id,
      storeId: draft.storeId,
      cashierId: draft.cashierId,
      cashierName: draft.cashierName,
      customerId: draft.customerId,
      customerName: draft.customerName,
      transactionNumber: txNumber,
      subtotal: draft.subtotal,
      discount: draft.discount,
      deliveryFee: draft.deliveryFee,
      total: draft.total,
      paymentAmount: draft.paymentAmount,
      changeAmount: draft.changeAmount,
      paymentMethod: draft.paymentMethod,
      transactionStatus: draft.transactionStatus,
      transactionNote: draft.transactionNote,
      qrisProofUrl: draft.qrisProofUrl,
      orderType: draft.orderType,
      driverId: draft.driverId,
      driverName: draft.driverName,
      deliveryAddress: draft.deliveryAddress,
      deliveryPhone: draft.deliveryPhone,
      deliveryStatus: draft.orderType == 'delivery' ? 'pending' : null,
      items: draft.items,
      createdAt: draft.createdAt,
    );

    if (!isOnline) {
      await _queueLocally(prepared);
      return TransactionModel.fromJson({
        ...prepared.toJson(),
        'is_pending_sync': true,
      });
    }

    try {
      final txId = await pushTransactionToSupabase(prepared);
      return await fetchTransactionById(txId) ?? prepared;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('socket') ||
          msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('failed host')) {
        await _queueLocally(prepared);
        return TransactionModel.fromJson({
          ...prepared.toJson(),
          'is_pending_sync': true,
        });
      }
      rethrow;
    }
  }

  Future<void> _queueLocally(TransactionModel tx) async {
    await LocalDatabase.instance.enqueueOfflineTransaction(tx);
    for (final item in tx.items) {
      if (item.productId != null && item.productCategory == 'barang') {
        await LocalDatabase.instance
            .updateCachedProductStock(item.productId!, -item.quantity);
      }
    }
  }

  Future<String> pushTransactionToSupabase(TransactionModel tx) async {
    final itemsPayload = tx.items
        .map((item) => {
              'product_id': item.productId,
              'product_name': item.productName,
              'product_category': item.productCategory,
              'unit': item.unit,
              'quantity': item.quantity,
              'original_price': item.originalPrice,
              'price': item.price,
              'cost_price': item.costPrice,
              'subtotal': item.subtotal,
              'rental_info': item.rentalInfo?.toJson(),
            })
        .toList();

    final result = await _client.rpc(
      'create_pos_transaction',
      params: {
        'p_store_id': tx.storeId,
        'p_transaction_number': tx.transactionNumber,
        'p_cashier_name': tx.cashierName,
        'p_customer_name': tx.customerName,
        'p_subtotal': tx.subtotal,
        'p_discount': tx.discount,
        'p_delivery_fee': tx.deliveryFee,
        'p_total': tx.total,
        'p_payment_amount': tx.paymentAmount,
        'p_change_amount': tx.changeAmount,
        'p_payment_method': tx.paymentMethod,
        'p_transaction_status': tx.transactionStatus,
        'p_transaction_note': tx.transactionNote,
        'p_qris_proof_url': tx.qrisProofUrl,
        'p_order_type': tx.orderType,
        'p_driver_id': tx.driverId,
        'p_driver_name': tx.driverName,
        'p_delivery_address': tx.deliveryAddress,
        'p_delivery_phone': tx.deliveryPhone,
        'p_items': itemsPayload,
      },
    );

    return result.toString();
  }

  /// Customer places an order directly from store catalog; creates pending order + chat notification for cashier.
  Future<CustomerOrderResult> submitCustomerOrder({
    required String storeId,
    required String customerName,
    required String orderType,
    required String paymentMethod,
    String? deliveryAddress,
    String? deliveryPhone,
    String? note,
    required List<Map<String, dynamic>> items,
  }) async {
    final res = await _client.rpc(
      'create_customer_order',
      params: {
        'p_store_id': storeId,
        'p_customer_name': customerName,
        'p_order_type': orderType,
        'p_payment_method': paymentMethod,
        'p_delivery_address': deliveryAddress,
        'p_delivery_phone': deliveryPhone,
        'p_note': note,
        'p_items': items,
      },
    );

    final map = Map<String, dynamic>.from(res as Map);
    return CustomerOrderResult(
      transactionId: map['transaction_id'].toString(),
      transactionNumber: map['transaction_number'].toString(),
      conversationId: map['conversation_id'].toString(),
      total: (map['total'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<List<TransactionModel>> fetchCustomerOrders(String customerId) async {
    final rows = await _client
        .from('transactions')
        .select('*, transaction_items(*)')
        .eq('customer_id', customerId)
        .order('created_at', ascending: false)
        .limit(50);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(TransactionModel.fromJson)
        .toList();
  }

  RealtimeChannel subscribeToStoreTransactions({
    required String storeId,
    required void Function() onChanged,
  }) {
    final channel = _client.channel('store-tx:$storeId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'transactions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'store_id',
            value: storeId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();
    return channel;
  }

  Future<void> removeRealtimeChannel(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }

  Future<TransactionModel?> fetchTransactionById(String id) async {
    final data = await _client
        .from('transactions')
        .select('*, transaction_items(*)')
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return TransactionModel.fromJson(data);
  }

  Future<List<TransactionModel>> fetchTransactions({
    required String storeId,
    String? cashierId,
    String? driverUserId,
    int limit = 200,
  }) async {
    var query = _client
        .from('transactions')
        .select('*, transaction_items(*)')
        .eq('store_id', storeId);

    if (cashierId != null) {
      query = query.eq('cashier_id', cashierId);
    }

    final rows = await query.order('created_at', ascending: false).limit(limit);
    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(TransactionModel.fromJson)
        .toList();
  }

  Future<List<TransactionModel>> fetchDriverDeliveries(String storeId) async {
    final rows = await _client
        .from('transactions')
        .select('*, transaction_items(*)')
        .eq('store_id', storeId)
        .eq('order_type', 'delivery')
        .order('created_at', ascending: false)
        .limit(100);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(TransactionModel.fromJson)
        .toList();
  }

  Future<void> acceptCustomerOrder({
    required String transactionId,
    required String cashierId,
    required String cashierName,
    required double totalAmount,
    DriverModel? driver,
  }) async {
    await _client.from('transactions').update({
      'cashier_id': cashierId,
      'cashier_name': cashierName,
      'transaction_status': 'completed',
      'payment_amount': totalAmount,
      if (driver != null) 'driver_id': driver.id,
      if (driver != null) 'driver_name': driver.driverName,
    }).eq('id', transactionId);
  }

  Future<void> markTransactionCompleted(String transactionId) async {
    await _client
        .from('transactions')
        .update({
          'transaction_status': 'completed',
          'delivery_status': 'delivered',
        })
        .eq('id', transactionId);
  }

  Future<void> updateDeliveryStatus({
    required String transactionId,
    required String deliveryStatus,
    bool markPaidIfDelivered = false,
  }) async {
    await _client.from('transactions').update({
      'delivery_status': deliveryStatus,
      if (markPaidIfDelivered && deliveryStatus == 'delivered')
        'transaction_status': 'completed',
    }).eq('id', transactionId);
  }

  Future<void> updateTransactionDriver({
    required String transactionId,
    required DriverModel driver,
  }) async {
    await _client.from('transactions').update({
      'driver_id': driver.id,
      'driver_name': driver.driverName,
    }).eq('id', transactionId);
  }

  Future<void> cancelTransaction(String transactionId) async {
    await _client.rpc(
      'cancel_pos_transaction',
      params: {'p_transaction_id': transactionId},
    );
  }

  Future<Map<String, dynamic>> processReturn({
    required String transactionId,
    required Map<String, double> returnItemQuantities,
  }) async {
    final payload = returnItemQuantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'item_id': e.key, 'quantity': e.value})
        .toList();

    final res = await _client.rpc(
      'process_pos_return',
      params: {
        'p_transaction_id': transactionId,
        'p_return_items': payload,
      },
    );

    return Map<String, dynamic>.from(res as Map);
  }
}
