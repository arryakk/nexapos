import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import 'supabase_service.dart';

class StorageService {
  SupabaseClient get _client => SupabaseService.client;

  Future<String> uploadProductImage({
    required String storeId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final path = '$storeId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from(AppConstants.bucketProductImages).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from(AppConstants.bucketProductImages).getPublicUrl(path);
  }

  Future<String> uploadReceiptProof({
    required String storeId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final path = '$storeId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from(AppConstants.bucketReceiptProofs).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    // Private bucket: return storage path; resolve signed URL when displaying
    return path;
  }

  Future<String> uploadChatAttachment({
    required String conversationId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final path = '$conversationId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from(AppConstants.bucketChatAttachments).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return path;
  }

  Future<String> uploadAvatar({
    required String userId,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final path = '$userId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
    await _client.storage.from(AppConstants.bucketAvatars).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from(AppConstants.bucketAvatars).getPublicUrl(path);
  }

  Future<String> createSignedUrl({
    required String bucket,
    required String pathOrUrl,
    int expiresInSeconds = 3600,
  }) async {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    return _client.storage
        .from(bucket)
        .createSignedUrl(pathOrUrl, expiresInSeconds);
  }
}
