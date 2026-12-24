import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/driver.dart';
import '../../models/store.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/receipt_dialog.dart';
import 'pos_dialogs.dart';

class CashierHistorySheet extends StatefulWidget {
  final StoreModel? store;

  const CashierHistorySheet({super.key, this.store});

  @override
  State<CashierHistorySheet> createState() => _CashierHistorySheetState();
}

class _CashierHistorySheetState extends State<CashierHistorySheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final auth = context.read<AuthProvider>();
    final profile = auth.profile;
    if (profile?.storeId == null) return;
    await context.read<TransactionProvider>().loadTransactions(
          storeId: profile!.storeId!,
          cashierId: profile.id,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final txProvider = context.watch<TransactionProvider>();
    final drivers = context.watch<AdminProvider>().drivers;
    final storeId = auth.profile?.storeId ?? '';

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                const Icon(Icons.history_rounded, color: Color(0xFF1D4ED8)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Riwayat Kasir (${auth.profile?.fullName ?? ''})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: txProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : txProvider.transactions.isEmpty
                    ? const Center(child: Text('Belum ada transaksi.'))
                    : ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(16),
                        itemCount: txProvider.transactions.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final tx = txProvider.transactions[i];
                          final within24h = DateTime.now()
                                  .difference(tx.createdAt)
                                  .inHours <
                              24;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tx.transactionNumber,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      _StatusPill(status: tx.transactionStatus),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${Formatters.dateTime(tx.createdAt)} • ${tx.paymentMethod.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${tx.items.length} item • ${tx.orderType == 'delivery' ? 'Antar (${tx.driverName ?? '-'})' : 'Di Tempat'}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      Text(
                                        Formatters.currency(tx.total),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: () => showDialog(
                                          context: context,
                                          builder: (_) => ReceiptDialog(
                                            transaction: tx,
                                            store: widget.store,
                                          ),
                                        ),
                                        icon: const Icon(Icons.receipt_long,
                                            size: 16),
                                        label: const Text('Nota Digital'),
                                      ),
                                      if (tx.transactionStatus == 'pending') ...[
                                        FilledButton.icon(
                                          onPressed: () async {
                                            final ok = await showAppConfirmDialog(
                                              context,
                                              title: 'Selesaikan Transaksi',
                                              message:
                                                  'Tandai transaksi COD ${tx.transactionNumber} sebagai Lunas?',
                                              confirmColor: Colors.green,
                                              icon: Icons.check_circle_outline,
                                            );
                                            if (!ok || !mounted) return;
                                            await txProvider.markCompleted(tx.id);
                                            await _refresh();
                                          },
                                          icon: const Icon(Icons.check, size: 16),
                                          label: const Text('ACC Lunas'),
                                        ),
                                        if (tx.orderType == 'delivery' &&
                                            drivers.isNotEmpty)
                                          DropdownButton<DriverModel>(
                                            hint: const Text('Ganti Driver'),
                                            items: drivers
                                                .map(
                                                  (d) => DropdownMenuItem(
                                                    value: d,
                                                    child: Text(d.driverName),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (d) async {
                                              if (d == null) return;
                                              await txProvider.changeDriver(
                                                  tx.id, d);
                                              await _refresh();
                                            },
                                          ),
                                      ],
                                      if (tx.transactionStatus != 'cancelled' &&
                                          within24h)
                                        OutlinedButton.icon(
                                          onPressed: () async {
                                            final prodProvider = context
                                                .read<ProductProvider>();
                                            final messenger =
                                                ScaffoldMessenger.of(context);
                                            final retMap =
                                                await showReturnItemsDialog(
                                              context,
                                              tx,
                                            );
                                            if (retMap == null || !mounted) return;
                                            final res =
                                                await txProvider.processReturn(
                                              transactionId: tx.id,
                                              returnItemQuantities: retMap,
                                            );
                                            if (!mounted) return;
                                            await prodProvider.loadProducts(
                                                storeId,
                                                isOnline: auth.isOnline);
                                            await _refresh();
                                            if (!mounted) return;
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Retur berhasil. Refund: ${Formatters.currency((res['total_refund'] as num?) ?? 0)}',
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                              Icons.assignment_return,
                                              size: 16),
                                          label: const Text('Retur'),
                                        ),
                                      if (tx.transactionStatus != 'cancelled')
                                        TextButton.icon(
                                          onPressed: () async {
                                            final prodProvider = context
                                                .read<ProductProvider>();
                                            final ok = await showAppConfirmDialog(
                                              context,
                                              title: 'Batalkan Transaksi',
                                              message:
                                                  'Batalkan transaksi ${tx.transactionNumber}? Stok barang akan dikembalikan.',
                                            );
                                            if (!ok || !mounted) return;
                                            await txProvider
                                                .cancelTransaction(tx.id);
                                            if (!mounted) return;
                                            await prodProvider.loadProducts(
                                                storeId,
                                                isOnline: auth.isOnline);
                                            await _refresh();
                                          },
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.red,
                                          ),
                                          icon: const Icon(Icons.cancel_outlined,
                                              size: 16),
                                          label: const Text('Batalkan'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      'completed' => (Colors.green.shade100, Colors.green.shade800, 'Lunas'),
      'pending' => (Colors.amber.shade100, Colors.amber.shade900, 'Pending'),
      _ => (Colors.red.shade100, Colors.red.shade800, 'Batal'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
