
import 'package:flutter/foundation.dart';

import '../models/discrepancy.dart';
import '../models/driver.dart';
import '../models/operational_cost.dart';
import '../models/restock_record.dart';
import '../models/staff.dart';
import '../services/admin_service.dart';
import '../services/staff_service.dart';
import '../services/storage_service.dart';

class AdminProvider extends ChangeNotifier {
  final StaffService _staffService = StaffService();
  final AdminService _adminService = AdminService();
  final StorageService _storageService = StorageService();

  List<StaffModel> _staff = [];
  List<DriverModel> _drivers = [];
  List<RestockRecordModel> _restockRecords = [];
  List<OperationalCostModel> _operationalCosts = [];
  List<DiscrepancyModel> _discrepancies = [];
  bool _isLoading = false;
  String? _error;

  List<StaffModel> get staff => _staff;
  List<DriverModel> get drivers => _drivers;
  List<RestockRecordModel> get restockRecords => _restockRecords;
  List<OperationalCostModel> get operationalCosts => _operationalCosts;
  List<DiscrepancyModel> get discrepancies => _discrepancies;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadAll(String storeId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _staffService.fetchStaff(storeId),
        _staffService.fetchDrivers(storeId),
        _adminService.fetchRestockRecords(storeId),
        _adminService.fetchOperationalCosts(storeId),
        _adminService.fetchDiscrepancies(storeId),
      ]);
      _staff = results[0] as List<StaffModel>;
      _drivers = results[1] as List<DriverModel>;
      _restockRecords = results[2] as List<RestockRecordModel>;
      _operationalCosts = results[3] as List<OperationalCostModel>;
      _discrepancies = results[4] as List<DiscrepancyModel>;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadDriversOnly(String storeId) async {
    try {
      _drivers = await _staffService.fetchDrivers(storeId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> createStaff({
    required String storeId,
    required String email,
    required String password,
    required String fullName,
    required String role,
    required List<String> roles,
    String phone = '',
  }) async {
    await _staffService.createStaffAccount(
      storeId: storeId,
      email: email,
      password: password,
      fullName: fullName,
      role: role,
      roles: roles,
      phone: phone,
    );
    await loadAll(storeId);
  }

  Future<void> updateStaffRoles({
    required String storeId,
    required String userId,
    required String role,
    required List<String> roles,
  }) async {
    await _staffService.updateUserRole(
      userId: userId,
      role: role,
      roles: roles,
    );
    await loadAll(storeId);
  }

  Future<void> toggleStaffActive({
    required String storeId,
    required String userId,
    required bool isActive,
  }) async {
    await _staffService.setUserActive(userId: userId, isActive: isActive);
    await loadAll(storeId);
  }

  Future<void> recordRestock({
    required String storeId,
    required String productId,
    required double quantity,
    double? totalWeight,
    int? numItems,
    required double totalCost,
    required double newSellingPrice,
    String note = '',
  }) async {
    await _adminService.recordRestock(
      storeId: storeId,
      productId: productId,
      quantity: quantity,
      totalWeight: totalWeight,
      numItems: numItems,
      totalCost: totalCost,
      newSellingPrice: newSellingPrice,
      note: note,
    );
    _restockRecords = await _adminService.fetchRestockRecords(storeId);
    notifyListeners();
  }

  Future<void> saveOperationalCost({
    String? id,
    required String storeId,
    required String costName,
    required double amount,
    String? description,
    required String personInCharge,
    required String picType,
    Uint8List? receiptBytes,
    String? existingReceiptUrl,
    required DateTime costDate,
  }) async {
    String? receiptUrl = existingReceiptUrl;
    if (receiptBytes != null) {
      receiptUrl = await _storageService.uploadReceiptProof(
        storeId: storeId,
        fileName: 'op_cost_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bytes: receiptBytes,
      );
    }

    await _adminService.saveOperationalCost(
      id: id,
      storeId: storeId,
      costName: costName,
      amount: amount,
      description: description,
      personInCharge: personInCharge,
      picType: picType,
      receiptImageUrl: receiptUrl,
      costDate: costDate,
    );
    _operationalCosts = await _adminService.fetchOperationalCosts(storeId);
    notifyListeners();
  }

  Future<void> deleteOperationalCost(String id, String storeId) async {
    await _adminService.deleteOperationalCost(id, storeId);
    _operationalCosts = _operationalCosts.where((c) => c.id != id).toList();
    notifyListeners();
  }

  Future<void> saveDiscrepancy({
    String? id,
    required String storeId,
    double expectedAmount = 0,
    double actualAmount = 0,
    required double difference,
    required String note,
    required DateTime discrepancyDate,
  }) async {
    await _adminService.saveDiscrepancy(
      id: id,
      storeId: storeId,
      expectedAmount: expectedAmount,
      actualAmount: actualAmount,
      difference: difference,
      note: note,
      discrepancyDate: discrepancyDate,
    );
    _discrepancies = await _adminService.fetchDiscrepancies(storeId);
    notifyListeners();
  }

  Future<void> deleteDiscrepancy(String id, String storeId) async {
    await _adminService.deleteDiscrepancy(id, storeId);
    _discrepancies = _discrepancies.where((d) => d.id != id).toList();
    notifyListeners();
  }

  Future<void> clearStoreTransactions(String storeId) async {
    await _adminService.clearStoreTransactions(storeId);
  }
}
