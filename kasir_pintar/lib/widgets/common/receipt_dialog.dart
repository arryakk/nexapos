import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/formatters.dart';
import '../../models/store.dart';
import '../../models/transaction.dart';

/// Digital receipt modal — strictly no Bluetooth printing features.
class ReceiptDialog extends StatelessWidget {
  final TransactionModel transaction;
  final StoreModel? store;

  const ReceiptDialog({
    super.key,
    required this.transaction,
    this.store,
  });

  String buildTextReceipt() {
    final buf = StringBuffer();
    buf.writeln(store?.storeName ?? 'NexaPos');
    if ((store?.storeAddress ?? '').isNotEmpty) {
      buf.writeln(store!.storeAddress);
    }
    if ((store?.phone ?? '').isNotEmpty) {
      buf.writeln('Telp: ${store!.phone}');
    }
    buf.writeln('--------------------------------');
    buf.writeln('No: ${transaction.transactionNumber}');
    buf.writeln('Tgl: ${Formatters.dateTime(transaction.createdAt)}');
    buf.writeln('Kasir: ${transaction.cashierName}');
    if ((transaction.customerName ?? '').isNotEmpty) {
      buf.writeln('Pelanggan: ${transaction.customerName}');
    }
    buf.writeln('Metode: ${transaction.paymentMethod.toUpperCase()}');
    if (transaction.transactionStatus == 'pending') {
      buf.writeln('STATUS: BELUM LUNAS (COD)');
    }
    if (transaction.orderType == 'delivery') {
      buf.writeln('Driver: ${transaction.driverName ?? '-'}');
      if (transaction.deliveryFee > 0) {
        buf.writeln('Ongkir: ${Formatters.currency(transaction.deliveryFee)}');
      }
    }
    buf.writeln('--------------------------------');
    for (final item in transaction.items) {
      buf.writeln(item.productName);
      buf.writeln(
        '${Formatters.number(item.quantity)} ${item.unit} x ${Formatters.currency(item.price)} = ${Formatters.currency(item.subtotal)}',
      );
    }
    buf.writeln('--------------------------------');
    buf.writeln('Subtotal: ${Formatters.currency(transaction.subtotal)}');
    if (transaction.discount > 0) {
      buf.writeln('Diskon: -${Formatters.currency(transaction.discount)}');
    }
    if (transaction.deliveryFee > 0) {
      buf.writeln('Ongkir: ${Formatters.currency(transaction.deliveryFee)}');
    }
    buf.writeln('TOTAL: ${Formatters.currency(transaction.total)}');
    buf.writeln('DIBAYAR: ${Formatters.currency(transaction.paymentAmount)}');
    if (transaction.paymentMethod == 'cash') {
      buf.writeln('KEMBALI: ${Formatters.currency(transaction.changeAmount)}');
    }
    buf.writeln('--------------------------------');
    buf.writeln('Terima Kasih');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF1D4ED8),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long, color: Colors.white),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Nota Digital Transaksi',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        store?.storeName ?? 'NexaPos',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if ((store?.storeAddress ?? '').isNotEmpty)
                        Text(
                          store!.storeAddress,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      if ((store?.phone ?? '').isNotEmpty)
                        Text(
                          'Telp: ${store!.phone}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      const Divider(height: 20),
                      _kv('No', transaction.transactionNumber),
                      _kv('Tanggal', Formatters.dateTime(transaction.createdAt)),
                      _kv('Kasir', transaction.cashierName),
                      if ((transaction.customerName ?? '').isNotEmpty)
                        _kv('Pelanggan', transaction.customerName!),
                      _kv('Metode', transaction.paymentMethod.toUpperCase()),
                      if (transaction.transactionStatus == 'pending')
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'STATUS: BELUM LUNAS (COD)',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      if (transaction.orderType == 'delivery') ...[
                        const Divider(height: 16),
                        const Text(
                          'PENGANTARAN',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${transaction.customerName ?? '-'} (${transaction.deliveryPhone ?? '-'})',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          transaction.deliveryAddress ?? '-',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          'Driver: ${transaction.driverName ?? '-'}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                      const Divider(height: 20),
                      ...transaction.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${Formatters.number(item.quantity)} ${item.unit} x ${Formatters.currency(item.price)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  Text(
                                    Formatters.currency(item.subtotal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 20),
                      _kv('Subtotal', Formatters.currency(transaction.subtotal)),
                      if (transaction.discount > 0)
                        _kv(
                          'Diskon Manual',
                          '-${Formatters.currency(transaction.discount)}',
                        ),
                      if (transaction.deliveryFee > 0)
                        _kv(
                          'Ongkos Kirim',
                          Formatters.currency(transaction.deliveryFee),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TOTAL',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            Formatters.currency(transaction.total),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                      _kv(
                        'Dibayar',
                        Formatters.currency(transaction.paymentAmount),
                      ),
                      if (transaction.paymentMethod == 'cash')
                        _kv(
                          'Kembali',
                          Formatters.currency(transaction.changeAmount),
                        ),
                      const SizedBox(height: 12),
                      const Text(
                        'Terima Kasih\nBarang yang sudah dibeli mengikuti kebijakan retur toko',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: buildTextReceipt()),
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nota disalin ke clipboard!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Salin'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse(
                              'https://wa.me/?text=${Uri.encodeComponent(buildTextReceipt())}',
                            );
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.chat, size: 16),
                          label: const Text('Kirim WA'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            SharePlus.instance.share(
                              ShareParams(
                                text: buildTextReceipt(),
                                subject: 'Nota Digital',
                              ),
                            );
                          },
                          icon: const Icon(Icons.share, size: 16),
                          label: const Text('Bagikan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Selesai & Tutup'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
