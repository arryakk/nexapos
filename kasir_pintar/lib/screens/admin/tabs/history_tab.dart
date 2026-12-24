import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/transaction.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/transaction_provider.dart';
import '../../../widgets/common/confirmation_dialog.dart';
import '../../../widgets/common/receipt_dialog.dart';
import '../../../widgets/common/signed_storage_image.dart';
import '../../cashier/pos_dialogs.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _exportCsv(List<TransactionModel> transactions) {
    final buf = StringBuffer();
    buf.writeln(
      'No Transaksi,Tanggal,Kasir,Pelanggan,Metode,Status,Subtotal,Diskon,Ongkir,Total Akhir',
    );
    for (final tx in transactions) {
      buf.writeln(
        '"${tx.transactionNumber}","${Formatters.dateTime(tx.createdAt)}","${tx.cashierName}","${tx.customerName ?? '-'}","${tx.paymentMethod.toUpperCase()}","${tx.transactionStatus.toUpperCase()}",${tx.subtotal},${tx.discount},${tx.deliveryFee},${tx.total}',
      );
    }
    SharePlus.instance.share(
      ShareParams(
        text: buf.toString(),
        subject: 'Laporan_Transaksi_Kasir_Pintar.csv',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final txProvider = context.watch<TransactionProvider>();
    final storeId = auth.profile?.storeId ?? '';
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = txProvider.transactions.where((tx) {
      if (q.isEmpty) return true;
      return tx.transactionNumber.toLowerCase().contains(q) ||
          tx.cashierName.toLowerCase().contains(q) ||
          (tx.customerName?.toLowerCase().contains(q) ?? false);
    }).toList();

    final grouped = <String, List<TransactionModel>>{};
    for (final tx in filtered) {
      final dateKey = Formatters.dateOnly(tx.createdAt);
      grouped.putIfAbsent(dateKey, () => []).add(tx);
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Riwayat Transaksi',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Cari No Struk / Kasir / Pelanggan',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: filtered.isEmpty
                        ? null
                        : () => _exportCsv(filtered),
                    icon: const Icon(Icons.download),
                    label: const Text('Export CSV'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: txProvider.isLoading && filtered.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : grouped.isEmpty
                    ? const Center(child: Text('Belum ada transaksi.'))
                    : ListView(
                        children: grouped.entries.map((entry) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ExpansionTile(
                              initiallyExpanded: grouped.keys.first == entry.key,
                              title: Text(
                                '${entry.key} (${entry.value.length} transaksi)',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              children: entry.value.map((tx) {
                                return ExpansionTile(
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${Formatters.timeOnly(tx.createdAt)} • ${tx.transactionNumber}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14),
                                        ),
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
                                  subtitle: Text(
                                    'Kasir: ${tx.cashierName} • ${tx.paymentMethod.toUpperCase()} • ${tx.transactionStatus.toUpperCase()}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Divider(),
                                          ...tx.items.map(
                                            (item) => Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 3),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    '${Formatters.number(item.quantity)} ${item.unit} x ${item.productName}',
                                                  ),
                                                  Text(Formatters.currency(
                                                      item.subtotal)),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (tx.qrisProofUrl != null &&
                                              tx.qrisProofUrl!.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            const Text(
                                              'Bukti QRIS:',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12),
                                            ),
                                            const SizedBox(height: 6),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: SignedStorageImage(
                                                bucket: AppConstants
                                                    .bucketReceiptProofs,
                                                pathOrUrl: tx.qrisProofUrl!,
                                                height: 160,
                                                fit: BoxFit.contain,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed: () => showDialog(
                                                  context: context,
                                                  builder: (_) => ReceiptDialog(
                                                    transaction: tx,
                                                    store: auth.store,
                                                  ),
                                                ),
                                                icon: const Icon(
                                                    Icons.receipt_long,
                                                    size: 16),
                                                label:
                                                    const Text('Nota Digital'),
                                              ),
                                              if (tx.transactionStatus ==
                                                  'pending')
                                                FilledButton.icon(
                                                  onPressed: () async {
                                                    await txProvider
                                                        .markCompleted(tx.id);
                                                    if (!mounted) return;
                                                    await txProvider
                                                        .loadTransactions(
                                                            storeId: storeId);
                                                  },
                                                  icon: const Icon(Icons.check,
                                                      size: 16),
                                                  label: const Text(
                                                      'Tandai Lunas'),
                                                ),
                                              if (tx.transactionStatus !=
                                                  'cancelled')
                                                OutlinedButton.icon(
                                                  onPressed: () async {
                                                    final prodProvider = context
                                                        .read<ProductProvider>();
                                                    final retMap =
                                                        await showReturnItemsDialog(
                                                            context, tx);
                                                    if (retMap == null ||
                                                        !mounted) {
                                                      return;
                                                    }
                                                    await txProvider
                                                        .processReturn(
                                                      transactionId: tx.id,
                                                      returnItemQuantities:
                                                          retMap,
                                                    );
                                                    if (!mounted) return;
                                                    await prodProvider
                                                        .loadProducts(storeId);
                                                    await txProvider
                                                        .loadTransactions(
                                                            storeId: storeId);
                                                  },
                                                  icon: const Icon(
                                                      Icons.assignment_return,
                                                      size: 16),
                                                  label: const Text('Retur'),
                                                ),
                                              if (tx.transactionStatus !=
                                                  'cancelled')
                                                TextButton.icon(
                                                  style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          Colors.red),
                                                  onPressed: () async {
                                                    final prodProvider = context
                                                        .read<ProductProvider>();
                                                    final ok =
                                                        await showAppConfirmDialog(
                                                      context,
                                                      title:
                                                          'Batalkan Transaksi',
                                                      message:
                                                          'Batalkan transaksi ini? Stok akan dikembalikan.',
                                                    );
                                                    if (!ok || !mounted) return;
                                                    await txProvider
                                                        .cancelTransaction(
                                                            tx.id);
                                                    if (!mounted) return;
                                                    await prodProvider
                                                        .loadProducts(storeId);
                                                    await txProvider
                                                        .loadTransactions(
                                                            storeId: storeId);
                                                  },
                                                  icon: const Icon(Icons.cancel,
                                                      size: 16),
                                                  label: const Text('Batal'),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          );
                        }).toList(),
                      ),
          ),
        ],
      ),
    );
  }
}
