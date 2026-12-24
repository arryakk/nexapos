import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../services/message_service.dart';
import '../services/notification_service.dart';

class ChatProvider extends ChangeNotifier {
  final MessageService _messageService = MessageService();

  List<ConversationModel> _conversations = [];
  List<ChatMessageModel> _messages = [];
  bool _isLoadingConversations = false;
  bool _isLoadingMessages = false;
  bool _isSending = false;
  String _realtimeStatus = 'disconnected';
  String? _error;
  String? _activeConversationId;
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _hasLoadedConversationsOnce = false;

  List<ConversationModel> get conversations => _conversations;
  List<ChatMessageModel> get messages => _messages;
  bool get isLoadingConversations => _isLoadingConversations;
  bool get isLoadingMessages => _isLoadingMessages;
  bool get isSending => _isSending;
  String get realtimeStatus => _realtimeStatus;
  String? get error => _error;
  int get totalUnreadCount =>
      _conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);

  Future<void> loadCustomerConversations(String customerId) async {
    _isLoadingConversations = true;
    _error = null;
    notifyListeners();
    try {
      final previous = Map<String, int>.fromEntries(
        _conversations.map((c) => MapEntry(c.id, c.unreadCount)),
      );
      _conversations =
          await _messageService.fetchCustomerConversations(customerId);
      _notifyNewUnread(previous, _conversations);
      _hasLoadedConversationsOnce = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoadingConversations = false;
      notifyListeners();
    }
  }

  Future<void> loadStoreConversations({
    required String storeId,
    required String currentUserId,
  }) async {
    _isLoadingConversations = true;
    _error = null;
    notifyListeners();
    try {
      final previous = Map<String, int>.fromEntries(
        _conversations.map((c) => MapEntry(c.id, c.unreadCount)),
      );
      _conversations = await _messageService.fetchStoreConversations(
        storeId,
        currentUserId: currentUserId,
      );
      _notifyNewUnread(previous, _conversations);
      _hasLoadedConversationsOnce = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoadingConversations = false;
      notifyListeners();
    }
  }

  void watchConversations({
    required String filterColumn,
    required String filterValue,
    required Future<void> Function() reload,
  }) {
    _messageService.subscribeToConversations(
      filterColumn: filterColumn,
      filterValue: filterValue,
      onChanged: () {
        reload();
      },
      onConnectionStatus: (status) {
        _realtimeStatus = status;
        notifyListeners();
      },
    );
  }

  Future<ConversationModel> startOrResumeCustomerConversation({
    required String storeId,
    required String customerId,
  }) async {
    final conv = await _messageService.getOrCreateConversation(
      storeId: storeId,
      customerId: customerId,
    );
    await loadCustomerConversations(customerId);
    return conv;
  }

  Future<void> openConversation({
    required String conversationId,
    required String currentUserId,
    bool autoAssignCashier = false,
  }) async {
    _activeConversationId = conversationId;
    _isLoadingMessages = true;
    _error = null;
    notifyListeners();

    try {
      if (autoAssignCashier) {
        await _messageService.assignCashier(
          conversationId: conversationId,
          cashierId: currentUserId,
        );
      }

      _messages = await _messageService.fetchMessages(conversationId);
      await _messageService.markMessagesAsRead(
        conversationId: conversationId,
        currentUserId: currentUserId,
      );

      _subscribeMessagesRealtime(
        conversationId: conversationId,
        currentUserId: currentUserId,
      );
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  void _subscribeMessagesRealtime({
    required String conversationId,
    required String currentUserId,
  }) {
    _messageService.subscribeToMessages(
      conversationId: conversationId,
      onInsert: (msg) async {
        final exists = _messages.any((m) => m.id == msg.id);
        if (!exists) {
          _messages = [..._messages, msg];
          notifyListeners();
        }
        if (msg.senderId != currentUserId) {
          NotificationService.instance.showChatNotification(
            title: msg.senderName?.isNotEmpty == true
                ? msg.senderName!
                : 'Pesan Baru',
            body: msg.messageText.isNotEmpty
                ? msg.messageText
                : 'Anda memiliki pesan baru',
            id: conversationId.hashCode,
          );
          await _messageService.markMessagesAsRead(
            conversationId: conversationId,
            currentUserId: currentUserId,
          );
        }
      },
      onUpdate: (msg) {
        _messages = _messages
            .map((m) => m.id == msg.id ? m.copyWith(isRead: msg.isRead) : m)
            .toList();
        notifyListeners();
      },
      onConnectionStatus: (status) {
        _realtimeStatus = status;
        notifyListeners();
        if ((status == 'channelError' || status == 'timedOut' || status == 'closed') &&
            _activeConversationId == conversationId) {
          _scheduleReconnect(
            conversationId: conversationId,
            currentUserId: currentUserId,
          );
        }
      },
    );
  }

  void _scheduleReconnect({
    required String conversationId,
    required String currentUserId,
  }) {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (_activeConversationId == conversationId) {
        _subscribeMessagesRealtime(
          conversationId: conversationId,
          currentUserId: currentUserId,
        );
      }
    });
  }

  Future<bool> sendMessage({
    required String conversationId,
    required String senderId,
    required String text,
    Uint8List? imageBytes,
    String? imageFileName,
  }) async {
    _isSending = true;
    _error = null;
    notifyListeners();
    try {
      final msg = await _messageService.sendMessage(
        conversationId: conversationId,
        senderId: senderId,
        messageText: text,
        imageBytes: imageBytes,
        imageFileName: imageFileName,
      );
      if (!_messages.any((m) => m.id == msg.id)) {
        _messages = [..._messages, msg];
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> closeConversation(String conversationId) async {
    await _messageService.closeConversation(conversationId);
    _conversations = _conversations
        .map((c) => c.id == conversationId ? c.copyWith(status: 'closed') : c)
        .toList();
    notifyListeners();
  }

  Future<void> reopenConversation(String conversationId) async {
    await _messageService.reopenConversation(conversationId);
    _conversations = _conversations
        .map((c) => c.id == conversationId ? c.copyWith(status: 'open') : c)
        .toList();
    notifyListeners();
  }

  Future<void> closeActiveMessageSubscription() async {
    _reconnectTimer?.cancel();
    if (_activeConversationId != null) {
      await _messageService.unsubscribeChannel('messages:$_activeConversationId');
      _activeConversationId = null;
    }
    _messages = [];
  }

  Future<void> disposeAll() async {
    _reconnectTimer?.cancel();
    _activeConversationId = null;
    _conversations = [];
    _messages = [];
    await _messageService.disposeAllSubscriptions();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  void _notifyNewUnread(
    Map<String, int> previous,
    List<ConversationModel> next,
  ) {
    if (!_hasLoadedConversationsOnce) return;
    for (final conv in next) {
      if (conv.id == _activeConversationId) continue;
      final prevCount = previous[conv.id] ?? 0;
      if (conv.unreadCount > prevCount) {
        final sender = conv.customerName ?? conv.storeName ?? 'Pesan Baru';
        NotificationService.instance.showChatNotification(
          title: sender,
          body: (conv.lastMessage ?? '').isNotEmpty
              ? conv.lastMessage!
              : 'Anda memiliki pesan baru',
          id: conv.id.hashCode,
        );
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _messageService.disposeAllSubscriptions();
    super.dispose();
  }
}
