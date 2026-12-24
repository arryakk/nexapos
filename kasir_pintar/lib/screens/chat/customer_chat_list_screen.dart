import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/store.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../services/profile_service.dart';
import 'chat_room_screen.dart';

class CustomerChatListScreen extends StatefulWidget {
  const CustomerChatListScreen({super.key});

  @override
  State<CustomerChatListScreen> createState() => _CustomerChatListScreenState();
}

class _CustomerChatListScreenState extends State<CustomerChatListScreen> {
  final ProfileService _profileService = ProfileService();
  ChatProvider? _chatProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAndWatch());
  }

  Future<void> _loadAndWatch() async {
    final auth = context.read<AuthProvider>();
    final chat = context.read<ChatProvider>();
    _chatProvider = chat;
    final uid = auth.profile?.id;
    if (uid == null) return;

    await chat.loadCustomerConversations(uid);
    chat.watchConversations(
      filterColumn: 'customer_id',
      filterValue: uid,
      reload: () => chat.loadCustomerConversations(uid),
    );
  }

  Future<void> _pickStoreAndStartChat() async {
    final auth = context.read<AuthProvider>();
    final chat = context.read<ChatProvider>();
    final uid = auth.profile?.id;
    if (uid == null) return;

    List<StoreModel> stores = [];
    try {
      stores = await _profileService.listAvailableStores();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat daftar toko: $e')),
      );
      return;
    }

    if (!mounted) return;
    if (stores.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada toko yang terdaftar.')),
      );
      return;
    }

    final selectedStore = await showDialog<StoreModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Toko untuk Chat'),
        content: SizedBox(
          width: 360,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: stores.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final s = stores[i];
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.store)),
                title: Text(s.storeName),
                subtitle: Text(s.storeAddress),
                onTap: () => Navigator.of(ctx).pop(s),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );

    if (selectedStore == null || !mounted) return;
    final conv = await chat.startOrResumeCustomerConversation(
      storeId: selectedStore.id,
      customerId: uid,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          conversation: conv,
          isCashierView: false,
        ),
      ),
    );
    if (mounted) {
      await chat.loadCustomerConversations(uid);
    }
  }

  @override
  void dispose() {
    _chatProvider?.disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();
    final uid = auth.profile?.id ?? '';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => chat.loadCustomerConversations(uid),
        child: Builder(
          builder: (context) {
            if (chat.isLoadingConversations && chat.conversations.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (chat.error != null && chat.conversations.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(chat.error!),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => chat.loadCustomerConversations(uid),
                      child: const Text('Muat Ulang'),
                    ),
                  ],
                ),
              );
            }
            if (chat.conversations.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Belum ada percakapan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tekan tombol di bawah untuk mulai chat dengan kasir toko.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _pickStoreAndStartChat,
                        icon: const Icon(Icons.add_comment_rounded),
                        label: const Text('Chat dengan Toko'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: chat.conversations.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final c = chat.conversations[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          c.isOpen ? Colors.blue.shade50 : Colors.grey.shade200,
                      child: Icon(
                        Icons.storefront_rounded,
                        color: c.isOpen ? Colors.blue.shade700 : Colors.grey,
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.storeName ?? 'Toko',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (c.lastMessageAt != null)
                          Text(
                            Formatters.timeOnly(c.lastMessageAt!),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.lastMessage ?? 'Ketuk untuk mulai mengirim pesan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (c.unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${c.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatRoomScreen(
                            conversation: c,
                            isCashierView: false,
                          ),
                        ),
                      );
                      if (mounted) {
                        await chat.loadCustomerConversations(uid);
                      }
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickStoreAndStartChat,
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text('Chat Toko'),
      ),
    );
  }
}
