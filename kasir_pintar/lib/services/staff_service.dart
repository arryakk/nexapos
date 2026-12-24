import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_exception.dart';
import '../models/driver.dart';
import '../models/staff.dart';
import 'supabase_service.dart';

class StaffService {
  SupabaseClient get _client => SupabaseService.client;

  Future<List<StaffModel>> fetchStaff(String storeId) async {
    final rows = await _client
        .from('staff')
        .select()
        .eq('store_id', storeId)
        .order('created_at', ascending: false);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(StaffModel.fromJson)
        .toList();
  }

  Future<List<DriverModel>> fetchDrivers(String storeId) async {
    final rows = await _client
        .from('drivers')
        .select()
        .eq('store_id', storeId)
        .eq('is_active', true)
        .order('driver_name', ascending: true);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(DriverModel.fromJson)
        .toList();
  }

  /// Calls `create-staff-account` Edge Function (Admin API stays strictly on backend).
  Future<StaffModel> createStaffAccount({
    required String storeId,
    required String email,
    required String password,
    required String fullName,
    required String role,
    required List<String> roles,
    String phone = '',
  }) async {
    final res = await _client.functions.invoke(
      'create-staff-account',
      body: {
        'store_id': storeId,
        'email': email.trim().toLowerCase(),
        'password': password,
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'role': role,
        'roles': roles,
      },
    );

    final data = res.data;
    if (res.status >= 400 || data is! Map<String, dynamic> || data['error'] != null) {
      final msg = data is Map ? (data['error']?.toString() ?? 'Gagal membuat staff') : 'Gagal membuat staff';
      throw AppException(msg);
    }

    return StaffModel.fromJson(data['staff'] as Map<String, dynamic>);
  }

  /// Calls `update-user-role` Edge Function.
  Future<void> updateUserRole({
    required String userId,
    required String role,
    required List<String> roles,
  }) async {
    final res = await _client.functions.invoke(
      'update-user-role',
      body: {
        'user_id': userId,
        'role': role,
        'roles': roles,
      },
    );

    final data = res.data;
    if (res.status >= 400 || (data is Map && data['error'] != null)) {
      final msg = data is Map ? (data['error']?.toString() ?? 'Gagal mengubah role') : 'Gagal mengubah role';
      throw AppException(msg);
    }
  }

  /// Calls `deactivate-user` Edge Function.
  Future<void> setUserActive({
    required String userId,
    required bool isActive,
  }) async {
    final res = await _client.functions.invoke(
      'deactivate-user',
      body: {
        'user_id': userId,
        'is_active': isActive,
      },
    );

    final data = res.data;
    if (res.status >= 400 || (data is Map && data['error'] != null)) {
      final msg = data is Map ? (data['error']?.toString() ?? 'Gagal mengubah status akun') : 'Gagal mengubah status akun';
      throw AppException(msg);
    }
  }

  /// Calls `assign-cashier` Edge Function for chat conversation assignment.
  Future<void> assignCashierToConversation({
    required String conversationId,
    String? cashierId,
  }) async {
    final res = await _client.functions.invoke(
      'assign-cashier',
      body: {
        'conversation_id': conversationId,
        'cashier_id': ?cashierId,
      },
    );

    final data = res.data;
    if (res.status >= 400 || (data is Map && data['error'] != null)) {
      final msg = data is Map ? (data['error']?.toString() ?? 'Gagal assign kasir') : 'Gagal assign kasir';
      throw AppException(msg);
    }
  }

  Future<void> updateStaffBasicInfo({
    required String staffId,
    required String storeId,
    required String employeeName,
    required String phone,
  }) async {
    await _client
        .from('staff')
        .update({
          'employee_name': employeeName.trim(),
          'phone': phone.trim(),
        })
        .eq('id', staffId)
        .eq('store_id', storeId);
  }
}
