
import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../services/product_service.dart';
import '../services/storage_service.dart';

class ProductProvider extends ChangeNotifier {
  final ProductService _productService = ProductService();
  final StorageService _storageService = StorageService();

  List<ProductModel> _products = [];
  bool _isLoading = false;
  String? _error;

  List<ProductModel> get products => _products;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadProducts(String storeId, {bool isOnline = true}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _products = await _productService.fetchProducts(
        storeId,
        isOnline: isOnline,
      );
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> uploadProductImage({
    required String storeId,
    required String fileName,
    required Uint8List bytes,
  }) {
    return _storageService.uploadProductImage(
      storeId: storeId,
      fileName: fileName,
      bytes: bytes,
    );
  }

  Future<void> saveProduct(ProductModel product, {required bool isEdit}) async {
    if (isEdit) {
      final updated = await _productService.updateProduct(product);
      _products = _products.map((p) => p.id == updated.id ? updated : p).toList();
    } else {
      final created = await _productService.createProduct(product);
      _products = [..._products, created]
        ..sort((a, b) => a.productName.compareTo(b.productName));
    }
    notifyListeners();
  }

  Future<void> deleteProduct({
    required String productId,
    required String storeId,
  }) async {
    await _productService.deleteProduct(productId: productId, storeId: storeId);
    _products = _products.where((p) => p.id != productId).toList();
    notifyListeners();
  }
}
