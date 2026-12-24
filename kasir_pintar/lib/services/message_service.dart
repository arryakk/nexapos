import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_exception.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

/// MessageService handles all two-way chat operations and Supabase Realtime subscriptions
/// between Customers and Cashiers/Admins.
class MessageService {
  final StorageService _storageService = StorageService();
  final Map<String, RealtimeChannel> _activeChannels = {};

  SupabaseClient get _client => SupabaseService.client;

  /// 1. Create or resume an open conversation between a customer and a store.
  Future<ConversationModel> getOrCreateConversation({
    required String storeId,
    required String customerId,
  }) async {
    try {
      final existing = await _client
          .from('chat_conversations')
          .select('*, stores(store_name)')
          .eq('store_id', storeId)
          .eq('customer_id', customerId)
          .eq('status', 'open')
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (existing != null) {
        return ConversationModel.fromJson(existing);
      }

      final created = await _client
          .from('chat_conversations')
          .insert({
            'store_id': storeId,
            'customer_id': customerId,
            'status': 'open',
          })
          .select('*, stores(store_name)')
          .single();

      return ConversationModel.fromJson(created);
    } catch (e) {
      throw AppException('Gagal membuka percakapan: $e', cause: e);
    }
  }

  /// 2A. Fetch conversation list for a Customer (includes unread counts).
  Future<List<ConversationModel>> fetchCustomerConversations(
    String customerId,
  ) async {
    try {
      final rows = await _client
          .from('chat_conversations')
          .select('*, stores(store_name)')
          .eq('customer_id', customerId)
          .order('updated_at', ascending: false);

      return await _attachUnreadCounts(
        (rows as List).whereType<Map<String, dynamic>>().toList(),
        currentUserId: customerId,
      );
    } catch (e) {
      throw AppException('Gagal memuat daftar percakapan: $e', cause: e);
    }
  }

  /// 2B. Fetch conversation list for a Store (Cashier / Admin / Owner).
  Future<List<ConversationModel>> fetchStoreConversations(
    String storeId, {
    required String currentUserId,
  }) async {
    try {
      final rows = await _client
          .from('chat_conversations')
          .select(
            '*, customer:profiles!chat_conversations_customer_id_fkey(full_name), cashier:profiles!chat_conversations_cashier_id_fkey(full_name)',
          )
          .eq('store_id', storeId)
          .order('updated_at', ascending: false);

      return await _attachUnreadCounts(
        (rows as List).whereType<Map<String, dynamic>>().toList(),
        currentUserId: currentUserId,
      );
    } catch (e) {
      throw AppException('Gagal memuat daftar chat pelanggan: $e', cause: e);
    }
  }

  Future<List<ConversationModel>> _attachUnreadCounts(
    List<Map<String, dynamic>> rawConversations, {
    required String currentUserId,
  }) async {
    if (rawConversations.isEmpty) return [];

    final convIds = rawConversations.map((c) => c['id'].toString()).toList();
    final unreadRows = await _client
        .from('chat_messages')
        .select('conversation_id')
        .inFilter('conversation_id', convIds)
        .eq('is_read', false)
        .neq('sender_id', currentUserId);

    final counts = <String, int>{};
    for (final row in (unreadRows as List).whereType<Map<String, dynamic>>()) {
      final cid = row['conversation_id'].toString();
      counts[cid] = (counts[cid] ?? 0) + 1;
    }

    return rawConversations.map((c) {
      final model = ConversationModel.fromJson(c);
      return model.copyWith(unreadCount: counts[model.id] ?? 0);
    }).toList();
  }

  /// 3. Fetch full message history for a conversation.
  Future<List<ChatMessageModel>> fetchMessages(String conversationId) async {
    try {
      final rows = await _client
          .from('chat_messages')
          .select('*, sender:profiles!chat_messages_sender_id_fkey(full_name)')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return (rows as List)
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList();
    } catch (e) {
      throw AppException('Gagal memuat riwayat pesan: $e', cause: e);
    }
  }

  /// 4. Send a text or image message. Last message on conversation is updated by DB trigger.
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String senderId,
    required String messageText,
    Uint8List? imageBytes,
    String? imageFileName,
  }) async {
    final trimmed = messageText.trim();
    if (trimmed.isEmpty && imageBytes == null) {
      throw const AppException('Pesan tidak boleh kosong.');
    }

    try {
      String? attachmentPath;
      String messageType = 'text';
      if (imageBytes != null) {
        attachmentPath = await _storageService.uploadChatAttachment(
          conversationId: conversationId,
          fileName: imageFileName ?? 'attachment.jpg',
          bytes: imageBytes,
        );
        messageType = 'image';
      }

      final inserted = await _client
          .from('chat_messages')
          .insert({
            'conversation_id': conversationId,
            'sender_id': senderId,
            'message_type': messageType,
            'message_text': trimmed,
            'attachment_url': attachmentPath,
            'is_read': false,
          })
          .select('*, sender:profiles!chat_messages_sender_id_fkey(full_name)')
          .single();

      return ChatMessageModel.fromJson(inserted);
    } catch (e) {
      throw AppException('Gagal mengirim pesan: $e', cause: e);
    }
  }

  /// 5. Subscribe to real-time INSERT and UPDATE events for a conversation's messages.
  RealtimeChannel subscribeToMessages({
    required String conversationId,
    required void Function(ChatMessageModel message) onInsert,
    required void Function(ChatMessageModel message) onUpdate,
    void Function(String status)? onConnectionStatus,
  }) {
    final channelKey = 'messages:$conversationId';
    unsubscribeChannel(channelKey);

    final channel = _client.channel(channelKey);
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isNotEmpty) {
              onInsert(ChatMessageModel.fromJson(record));
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isNotEmpty) {
              onUpdate(ChatMessageModel.fromJson(record));
            }
          },
        )
        .subscribe((status, [error]) {
          onConnectionStatus?.call(status.name);
        });

    _activeChannels[channelKey] = channel;
    return channel;
  }

  /// Subscribe to conversation list changes (for Cashier inbox / Customer list).
  RealtimeChannel subscribeToConversations({
    required String filterColumn,
    required String filterValue,
    required void Function() onChanged,
    void Function(String status)? onConnectionStatus,
  }) {
    final channelKey = 'conversations:$filterColumn:$filterValue';
    unsubscribeChannel(channelKey);

    final channel = _client.channel(channelKey);
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_conversations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: filterColumn,
            value: filterValue,
          ),
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (_) => onChanged(),
        )
        .subscribe((status, [error]) {
          onConnectionStatus?.call(status.name);
        });

    _activeChannels[channelKey] = channel;
    return channel;
  }

  /// 6. Mark all incoming messages in a conversation as read.
  Future<void> markMessagesAsRead({
    required String conversationId,
    required String currentUserId,
  }) async {
    try {
      await _client
          .from('chat_messages')
          .update({'is_read': true})
          .eq('conversation_id', conversationId)
          .neq('sender_id', currentUserId)
          .eq('is_read', false);
    } catch (_) {
      // Non-fatal UI status update
    }
  }

  /// 7. Claim/assign conversation to active cashier.
  Future<void> assignCashier({
    required String conversationId,
    required String cashierId,
  }) async {
    await _client
        .from('chat_conversations')
        .update({'cashier_id': cashierId})
        .eq('id', conversationId);
  }

  /// 8. Close a completed conversation.
  Future<void> closeConversation(String conversationId) async {
    try {
      await _client
          .from('chat_conversations')
          .update({'status': 'closed'})
          .eq('id', conversationId);
    } catch (e) {
      throw AppException('Gagal menutup percakapan: $e', cause: e);
    }
  }

  Future<void> reopenConversation(String conversationId) async {
    try {
      await _client
          .from('chat_conversations')
          .update({'status': 'open'})
          .eq('id', conversationId);
    } catch (e) {
      throw AppException('Gagal membuka kembali percakapan: $e', cause: e);
    }
  }

  /// 9 & 10. Cleanly release a single or all Realtime subscriptions.
  Future<void> unsubscribeChannel(String channelKey) async {
    final existing = _activeChannels.remove(channelKey);
    if (existing != null) {
      await _client.removeChannel(existing);
    }
  }

  Future<void> disposeAllSubscriptions() async {
    final keys = _activeChannels.keys.toList();
    for (final k in keys) {
      await unsubscribeChannel(k);
    }
  }
}
