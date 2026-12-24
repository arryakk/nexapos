import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/conversation.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/chat/message_bubble.dart';

class ChatRoomScreen extends StatefulWidget {
  final ConversationModel conversation;
  final bool isCashierView;

  const ChatRoomScreen({
    super.key,
    required this.conversation,
    required this.isCashierView,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  late ConversationModel _conversation;
  ChatProvider? _chatProvider;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _conversation = widget.conversation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initRoom();
    });
  }

  Future<void> _initRoom() async {
    final auth = context.read<AuthProvider>();
    final chat = context.read<ChatProvider>();
    _chatProvider = chat;
    final uid = auth.profile?.id;
    if (uid == null) return;

    await chat.openConversation(
      conversationId: _conversation.id,
      currentUserId: uid,
      autoAssignCashier:
          widget.isCashierView && _conversation.cashierId == null,
    );
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isOnline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chat real-time memerlukan koneksi internet.'),
        ),
      );
      return;
    }

    final text = _msgCtrl.text.trim();
    if (text.isEmpty || auth.profile == null) return;

    _msgCtrl.clear();
    final ok = await context.read<ChatProvider>().sendMessage(
          conversationId: _conversation.id,
          senderId: auth.profile!.id,
          text: text,
        );
    if (ok) {
      _scrollToBottom();
    } else if (mounted) {
      final err = context.read<ChatProvider>().error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Gagal mengirim pesan')),
      );
    }
  }

  Future<void> _sendImage() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isOnline || auth.profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Upload gambar memerlukan koneksi internet.'),
        ),
      );
      return;
    }

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 75,
    );
    if (picked == null || !mounted) return;
    final Uint8List bytes = await picked.readAsBytes();
    if (!mounted) return;

    final ok = await context.read<ChatProvider>().sendMessage(
          conversationId: _conversation.id,
          senderId: auth.profile!.id,
          text: _msgCtrl.text.trim(),
          imageBytes: bytes,
          imageFileName: picked.name,
        );
    if (ok) {
      _msgCtrl.clear();
      _scrollToBottom();
    }
  }

  Future<void> _toggleStatus() async {
    final chat = context.read<ChatProvider>();
    if (_conversation.isOpen) {
      await chat.closeConversation(_conversation.id);
      setState(() => _conversation = _conversation.copyWith(status: 'closed'));
    } else {
      await chat.reopenConversation(_conversation.id);
      setState(() => _conversation = _conversation.copyWith(status: 'open'));
    }
  }

  @override
  void dispose() {
    _chatProvider?.closeActiveMessageSubscription();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();
    final uid = auth.profile?.id ?? '';

    if (chat.messages.length != _lastMessageCount) {
      _lastMessageCount = chat.messages.length;
      _scrollToBottom();
    }

    final title = widget.isCashierView
        ? (_conversation.customerName ?? 'Pelanggan')
        : (_conversation.storeName ?? 'Kasir Toko');

    final isConnected = chat.realtimeStatus == 'subscribed';

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16)),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: !auth.isOnline
                        ? Colors.red
                        : (isConnected ? Colors.green : Colors.orange),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  !auth.isOnline
                      ? 'Offline'
                      : (_conversation.isOpen
                          ? (isConnected ? 'Realtime Aktif' : 'Menyambungkan...')
                          : 'Percakapan Ditutup'),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (widget.isCashierView)
            TextButton.icon(
              onPressed: _toggleStatus,
              icon: Icon(
                _conversation.isOpen
                    ? Icons.check_circle_outline
                    : Icons.lock_open_rounded,
                size: 18,
              ),
              label: Text(_conversation.isOpen ? 'Tutup Chat' : 'Buka Lagi'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (!auth.isOnline)
            Container(
              width: double.infinity,
              color: Colors.red.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Anda sedang offline. Pesan real-time tidak dapat dikirim atau diterima hingga terhubung kembali.',
                style: TextStyle(fontSize: 12, color: Colors.red.shade800),
              ),
            ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (chat.isLoadingMessages) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (chat.error != null && chat.messages.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 42, color: Colors.red),
                          const SizedBox(height: 10),
                          Text(chat.error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _initRoom,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (chat.messages.isEmpty) {
                  return Center(
                    child: Text(
                      widget.isCashierView
                          ? 'Belum ada pesan pada percakapan ini.'
                          : 'Mulai percakapan dengan mengirim pesan ke kasir.',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: chat.messages.length,
                  itemBuilder: (ctx, i) {
                    final msg = chat.messages[i];
                    final isMine = msg.senderId == uid;
                    return MessageBubble(
                      message: msg,
                      isMine: isMine,
                      fallbackSenderName: widget.isCashierView
                          ? (_conversation.customerName ?? 'Pelanggan')
                          : 'Kasir',
                    );
                  },
                );
              },
            ),
          ),
          if (!_conversation.isOpen)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: Colors.grey.shade200,
              child: const Text(
                'Percakapan ini telah ditutup oleh kasir.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          else
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: chat.isSending ? null : _sendImage,
                      icon: const Icon(Icons.image_outlined),
                      tooltip: 'Kirim Gambar',
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(),
                        decoration: InputDecoration(
                          hintText: 'Tulis pesan...',
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: chat.isSending ? null : _sendText,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(14),
                        minimumSize: const Size(48, 48),
                      ),
                      child: chat.isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
