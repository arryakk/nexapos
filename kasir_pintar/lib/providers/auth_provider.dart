import 'package:flutter/foundation.dart';

import '../core/config/supabase_config.dart';
import '../database/local_database.dart';
import '../models/profile.dart';
import '../models/store.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../services/storage_service.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final StorageService _storageService = StorageService();
  final SyncService _syncService = SyncService();

  ProfileModel? _profile;
  StoreModel? _store;
  bool _isLoading = false;
  bool _isInitializing = true;
  bool _holdingRedirect = false;
  bool _isOnline = true;
  int _pendingSyncCount = 0;
  String? _errorMessage;

  ProfileModel? get profile => _profile;
  StoreModel? get store => _store;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  bool get isHoldingRedirect => _holdingRedirect;
  bool get isAuthenticated => _profile != null;
  bool get isSupabaseConfigured => SupabaseConfig.isConfigured && SupabaseService.isInitialized;
  bool get isOnline => _isOnline;
  int get pendingSyncCount => _pendingSyncCount;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _isOnline = await _syncService.checkIsOnline();
      _syncService.startConnectivityListener((online) async {
        final becameOnline = !_isOnline && online;
        _isOnline = online;
        notifyListeners();
        if (becameOnline && _profile?.storeId != null) {
          await syncPendingTransactions();
        }
      });

      if (SupabaseService.isInitialized) {
        _profile = await _authService.restoreOrRefreshSession();
        if (_profile?.storeId != null) {
          _store = await _profileService.getStoreById(_profile!.storeId!);
          _pendingSyncCount =
              await _syncService.getPendingCount(_profile!.storeId!);
          if (_isOnline && _pendingSyncCount > 0) {
            await syncPendingTransactions();
          }
        }
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
    bool holdRedirect = false,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      _profile = await _authService.signIn(email: email, password: password);
      if (_profile?.storeId != null) {
        _store = await _profileService.getStoreById(_profile!.storeId!);
        _pendingSyncCount =
            await _syncService.getPendingCount(_profile!.storeId!);
      } else {
        _store = null;
      }
      _holdingRedirect = holdRedirect;
      notifyListeners();
      return true;
    } catch (e) {
      _holdingRedirect = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  void releaseRedirect() {
    if (!_holdingRedirect) return;
    _holdingRedirect = false;
    notifyListeners();
  }

  Future<bool> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      final prof = await _authService.registerCustomer(
        fullName: fullName,
        email: email,
        password: password,
        phone: phone,
      );
      if (prof == null) {
        _errorMessage =
            'Akun berhasil dibuat! Silakan cek email Anda untuk konfirmasi sebelum login.';
        notifyListeners();
        return false;
      }
      _profile = prof;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> registerOwnerWithStore({
    required String ownerName,
    required String email,
    required String password,
    required String storeName,
    required String storeAddress,
    required String phone,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      final prof = await _authService.registerOwnerWithStore(
        ownerName: ownerName,
        email: email,
        password: password,
        storeName: storeName,
        storeAddress: storeAddress,
        phone: phone,
      );
      if (prof == null) {
        _errorMessage =
            'Akun berhasil didaftarkan! Konfirmasi email terlebih dahulu, lalu login untuk menyelesaikan setup toko.';
        notifyListeners();
        return false;
      }
      _profile = prof;
      if (_profile?.storeId != null) {
        _store = await _profileService.getStoreById(_profile!.storeId!);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> setupStoreForCurrentUser({
    required String ownerName,
    required String storeName,
    required String storeAddress,
    required String phone,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      _profile = await _authService.setupStoreForCurrentUser(
        ownerName: ownerName,
        storeName: storeName,
        storeAddress: storeAddress,
        phone: phone,
      );
      if (_profile?.storeId != null) {
        _store = await _profileService.getStoreById(_profile!.storeId!);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> resetPassword(String email) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await _authService.resetPassword(email);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<String> uploadAvatar({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final uid = _profile?.id;
    if (uid == null) {
      throw StateError('Belum login');
    }
    return _storageService.uploadAvatar(
      userId: uid,
      fileName: fileName,
      bytes: bytes,
    );
  }

  Future<bool> updateMyProfile({
    required String fullName,
    required String phone,
    String? avatarUrl,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      _profile = await _profileService.updateMyProfile(
        fullName: fullName,
        phone: phone,
        avatarUrl: avatarUrl,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updateStoreSettings(StoreModel updated) async {
    _store = await _profileService.updateStore(updated);
    notifyListeners();
  }

  Future<void> refreshStore() async {
    if (_profile?.storeId == null) return;
    _store = await _profileService.getStoreById(_profile!.storeId!);
    notifyListeners();
  }

  Future<SyncResult> syncPendingTransactions() async {
    final storeId = _profile?.storeId;
    if (storeId == null) {
      return const SyncResult(syncedCount: 0, failedCount: 0, errors: []);
    }
    final res = await _syncService.syncQueuedTransactions(storeId);
    _pendingSyncCount = await _syncService.getPendingCount(storeId);
    notifyListeners();
    return res;
  }

  Future<void> refreshPendingSyncCount() async {
    final storeId = _profile?.storeId;
    if (storeId == null) return;
    _pendingSyncCount = await _syncService.getPendingCount(storeId);
    notifyListeners();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    await LocalDatabase.instance.clearAllCache();
    _profile = null;
    _store = null;
    _holdingRedirect = false;
    _pendingSyncCount = 0;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _syncService.dispose();
    super.dispose();
  }
}
