
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/driver.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../models/transaction_item.dart';
import '../services/storage_service.dart';
import '../services/transaction_service.dart';

class CartLine {
  final ProductModel product;
  final double quantity;
  final double finalPrice;
  final RentalInfo? rentalInfo;

  const CartLine({
    required this.product,
    required this.quantity,
    required this.finalPrice,
    this.rentalInfo,
  });

  double get subtotal => finalPrice * quantity;

  CartLine copyWith({double? quantity}) {
    return CartLine(
      product: product,
      quantity: quantity ?? this.quantity,
      finalPrice: finalPrice,
      rentalInfo: rentalInfo,
    );
  }
}

class TransactionProvider extends ChangeNotifier {
  static const _uuid = Uuid();
  final TransactionService _txService = TransactionService();
  final StorageService _storageService = StorageService();

  final List<CartLine> _cart = [];
  List<TransactionModel> _transactions = [];
  List<TransactionModel> _customerOrders = [];
  RealtimeChannel? _storeTxChannel;
  bool _isLoading = false;
  String? _error;

  List<CartLine> get cart => List.unmodifiable(_cart);
  List<TransactionModel> get transactions => List.unmodifiable(_transactions);
  List<TransactionModel> get customerOrders => List.unmodifiable(_customerOrders);
  List<TransactionModel> get incomingCustomerOrders => _transactions
      .where(
        (t) => t.orderSource == 'customer' && t.transactionStatus == 'pending',
      )
      .toList();
  bool get isLoading => _isLoading;
  String? get error => _error;

  double get cartSubtotal =>
      _cart.fold<double>(0, (sum, line) => sum + line.subtotal);

  int get cartItemCount => _cart.fold<int>(
        0,
        (sum, line) => sum + (line.product.unit == 'kg' ? 1 : line.quantity.ceil()),
      );

  String? addProductToCart(ProductModel product) {
    if (product.isStockTracked && product.stock <= 0) {
      return 'Stok ${product.productName} habis!';
    }

    final idx = _cart.indexWhere(
      (c) => c.product.id == product.id && c.rentalInfo == null,
    );

    if (idx != -1) {
      final current = _cart[idx];
      final nextQty = current.quantity + 1;
      if (product.isStockTracked && nextQty > product.stock) {
        return 'Stok ${product.productName} tidak cukup! (Sisa: ${product.stock})';
      }
      _cart[idx] = current.copyWith(quantity: nextQty);
    } else {
      _cart.add(
        CartLine(
          product: product,
          quantity: 1,
          finalPrice: product.effectivePrice,
        ),
      );
    }
    notifyListeners();
    return null;
  }

  String? addWeightedProductToCart(ProductModel product, double quantityInKg) {
    if (quantityInKg <= 0) return 'Berat harus lebih dari 0.';
    final idx = _cart.indexWhere((c) => c.product.id == product.id);
    final existingQty = idx != -1 ? _cart[idx].quantity : 0.0;
    final nextQty = existingQty + quantityInKg;

    if (product.isStockTracked && nextQty > product.stock) {
      return 'Total stok ${product.productName} tidak cukup! (Sisa: ${product.stock} kg)';
    }

    if (idx != -1) {
      _cart[idx] = _cart[idx].copyWith(quantity: nextQty);
    } else {
      _cart.add(
        CartLine(
          product: product,
          quantity: quantityInKg,
          finalPrice: product.effectivePrice,
        ),
      );
    }
    notifyListeners();
    return null;
  }

  void addRentalProductToCart(ProductModel product, RentalInfo rentalInfo) {
    _cart.add(
      CartLine(
        product: product,
        quantity: rentalInfo.duration.toDouble(),
        finalPrice: product.effectivePrice,
        rentalInfo: rentalInfo,
      ),
    );
    notifyListeners();
  }

  void updateCartQuantity(int index, double deltaSteps) {
    if (index < 0 || index >= _cart.length) return;
    final line = _cart[index];
    final step = line.product.unit == 'kg' ? deltaSteps * 0.1 : deltaSteps;
    var nextQty = ((line.quantity + step) * 1000).round() / 1000;
    final minQty = line.product.unit == 'kg' ? 0.1 : 1.0;

    if (nextQty < minQty) {
      nextQty = minQty;
    }
    if (line.product.isStockTracked && nextQty > line.product.stock) {
      nextQty = line.product.stock;
    }
    _cart[index] = line.copyWith(quantity: nextQty);
    notifyListeners();
  }

  void removeCartItem(int index) {
    if (index < 0 || index >= _cart.length) return;
    _cart.removeAt(index);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  Future<TransactionModel> checkout({
    required String storeId,
    required String cashierId,
    required String cashierName,
    required String? customerName,
    required double manualDiscount,
    required double deliveryFee,
    required String paymentMethod,
    required double paymentAmount,
    required String orderType,
    DriverModel? driver,
    String? deliveryAddress,
    String? deliveryPhone,
    Uint8List? qrisProofBytes,
    String? note,
    required bool isOnline,
  }) async {
    if (_cart.isEmpty) {
      throw StateError('Keranjang masih kosong.');
    }

    String? qrisPath;
    if (paymentMethod == 'qris' && qrisProofBytes != null && isOnline) {
      qrisPath = await _storageService.uploadReceiptProof(
        storeId: storeId,
        fileName: 'qris_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bytes: qrisProofBytes,
      );
    }

    final subtotal = cartSubtotal;
    final total = (subtotal - manualDiscount + (orderType == 'delivery' ? deliveryFee : 0))
        .clamp(0, double.infinity)
        .toDouble();
    final finalPayment = paymentMethod == 'cash' ? paymentAmount : total;
    final change = paymentMethod == 'cash' ? (finalPayment - total) : 0.0;

    final txId = _uuid.v4();
    final items = _cart
        .map(
          (line) => TransactionItemModel(
            id: _uuid.v4(),
            transactionId: txId,
            productId: line.product.id,
            productName: line.product.productName,
            productCategory: line.product.category,
            unit: line.product.unit,
            quantity: line.quantity,
            originalPrice: line.product.sellingPrice,
            price: line.finalPrice,
            costPrice: line.product.purchasePrice,
            subtotal: line.subtotal,
            rentalInfo: line.rentalInfo,
          ),
        )
        .toList();

    final draft = TransactionModel(
      id: txId,
      storeId: storeId,
      cashierId: cashierId,
      cashierName: cashierName,
      customerName: customerName?.trim().isEmpty == true ? null : customerName?.trim(),
      transactionNumber: 'TRX-${DateTime.now().millisecondsSinceEpoch}',
      subtotal: subtotal,
      discount: manualDiscount,
      deliveryFee: orderType == 'delivery' ? deliveryFee : 0,
      total: total,
      paymentAmount: finalPayment,
      changeAmount: change,
      paymentMethod: paymentMethod,
      transactionStatus: paymentMethod == 'cod' ? 'pending' : 'completed',
      transactionNote: note,
      qrisProofUrl: qrisPath,
      orderType: orderType,
      driverId: orderType == 'delivery' ? driver?.id : null,
      driverName: orderType == 'delivery' ? driver?.driverName : null,
      deliveryAddress: orderType == 'delivery' ? deliveryAddress : null,
      deliveryPhone: orderType == 'delivery' ? deliveryPhone : null,
      deliveryStatus: orderType == 'delivery' ? 'pending' : null,
      items: items,
      createdAt: DateTime.now(),
    );

    final saved = await _txService.submitTransaction(
      draft: draft,
      isOnline: isOnline,
    );

    _cart.clear();
    _transactions = [saved, ..._transactions];
    notifyListeners();
    return saved;
  }

  Future<void> loadTransactions({
    required String storeId,
    String? cashierId,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _transactions = await _txService.fetchTransactions(
        storeId: storeId,
        cashierId: cashierId,
      );
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadDriverDeliveries(String storeId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _transactions = await _txService.fetchDriverDeliveries(storeId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadCustomerOrders(String customerId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _customerOrders = await _txService.fetchCustomerOrders(customerId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CustomerOrderResult> submitCustomerOrder({
    required String storeId,
    required String customerName,
    required String orderType,
    required String paymentMethod,
    String? deliveryAddress,
    String? deliveryPhone,
    String? note,
    required List<Map<String, dynamic>> items,
  }) {
    return _txService.submitCustomerOrder(
      storeId: storeId,
      customerName: customerName,
      orderType: orderType,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
      deliveryPhone: deliveryPhone,
      note: note,
      items: items,
    );
  }

  void watchStoreTransactions(String storeId) {
    stopWatchingStoreTransactions();
    _storeTxChannel = _txService.subscribeToStoreTransactions(
      storeId: storeId,
      onChanged: () => loadTransactions(storeId: storeId),
    );
  }

  Future<void> stopWatchingStoreTransactions() async {
    final ch = _storeTxChannel;
    if (ch != null) {
      _storeTxChannel = null;
      await _txService.removeRealtimeChannel(ch);
    }
  }

  Future<void> acceptCustomerOrder({
    required String transactionId,
    required String cashierId,
    required String cashierName,
    required double totalAmount,
    DriverModel? driver,
  }) async {
    await _txService.acceptCustomerOrder(
      transactionId: transactionId,
      cashierId: cashierId,
      cashierName: cashierName,
      totalAmount: totalAmount,
      driver: driver,
    );
  }

  Future<void> markCompleted(String transactionId) async {
    await _txService.markTransactionCompleted(transactionId);
  }

  Future<void> updateDeliveryStatus({
    required String transactionId,
    required String deliveryStatus,
    bool markPaid = false,
  }) async {
    await _txService.updateDeliveryStatus(
      transactionId: transactionId,
      deliveryStatus: deliveryStatus,
      markPaidIfDelivered: markPaid,
    );
  }

  Future<void> changeDriver(String transactionId, DriverModel driver) async {
    await _txService.updateTransactionDriver(
      transactionId: transactionId,
      driver: driver,
    );
  }

  Future<void> cancelTransaction(String transactionId) async {
    await _txService.cancelTransaction(transactionId);
  }

  Future<Map<String, dynamic>> processReturn({
    required String transactionId,
    required Map<String, double> returnItemQuantities,
  }) {
    return _txService.processReturn(
      transactionId: transactionId,
      returnItemQuantities: returnItemQuantities,
    );
  }

  @override
  void dispose() {
    stopWatchingStoreTransactions();
    super.dispose();
  }
}
