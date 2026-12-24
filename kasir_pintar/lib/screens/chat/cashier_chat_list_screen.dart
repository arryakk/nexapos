import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import 'chat_room_screen.dart';

class CashierChatListScreen extends StatefulWidget {
  const CashierChatListScreen({super.key});

  @override
  State<CashierChatListScreen> createState() => _CashierChatListScreenState();
}

class _CashierChatListScreenState extends State<CashierChatListScreen> {
  String _filter = 'open'; // open, closed, all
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
    final storeId = auth.profile?.storeId;
    final uid = auth.profile?.id;
    if (storeId == null || uid == null) return;

    await chat.loadStoreConversations(storeId: storeId, currentUserId: uid);
    chat.watchConversations(
      filterColumn: 'store_id',
      filterValue: storeId,
      reload: () =>
          chat.loadStoreConversations(storeId: storeId, currentUserId: uid),
    );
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
    final storeId = auth.profile?.storeId ?? '';
    final uid = auth.profile?.id ?? '';

    final filtered = chat.conversations.where((c) {
      if (_filter == 'all') return true;
      return c.status == _filter;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Pesan Pelanggan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'open', label: Text('Aktif')),
                  ButtonSegment(value: 'closed', label: Text('Ditutup')),
                  ButtonSegment(value: 'all', label: Text('Semua')),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => chat.loadStoreConversations(
              storeId: storeId,
              currentUserId: uid,
            ),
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
                          onPressed: _loadAndWatch,
                          child: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  );
                }
                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'Tidak ada percakapan $_filter.',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final c = filtered[i];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: c.isOpen
                              ? Colors.green.shade50
                              : Colors.grey.shade200,
                          child: Icon(
                            Icons.person_outline,
                            color: c.isOpen
                                ? Colors.green.shade700
                                : Colors.grey.shade600,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.customerName ?? 'Pelanggan',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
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
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.lastMessage ?? '(Belum ada pesan)',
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
                            const SizedBox(height: 4),
                            Text(
                              c.cashierName != null
                                  ? 'Ditangani: ${c.cashierName}'
                                  : 'Belum diambil kasir',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatRoomScreen(
                                conversation: c,
                                isCashierView: true,
                              ),
                            ),
                          );
                          if (mounted) {
                            await chat.loadStoreConversations(
                              storeId: storeId,
                              currentUserId: uid,
                            );
                          }
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
