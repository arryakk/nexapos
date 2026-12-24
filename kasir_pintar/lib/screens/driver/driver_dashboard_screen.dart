import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common/confirmation_dialog.dart';

class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDeliveries());
  }

  Future<void> _loadDeliveries() async {
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;
    await context.read<TransactionProvider>().loadDriverDeliveries(storeId);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final txProvider = context.watch<TransactionProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard Driver',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            Text(
              '${auth.store?.storeName ?? ''} • ${auth.profile?.fullName ?? ''}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loadDeliveries,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () async {
              final ok = await showAppConfirmDialog(
                context,
                title: 'Logout',
                message: 'Keluar dari akun Driver?',
                confirmLabel: 'Logout',
              );
              if (ok && mounted) await auth.signOut();
            },
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDeliveries,
        child: txProvider.isLoading && txProvider.transactions.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : txProvider.transactions.isEmpty
                ? const Center(
                    child: Text('Belum ada tugas pengiriman untuk Anda.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: txProvider.transactions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final tx = txProvider.transactions[i];
                      final status = tx.deliveryStatus ?? 'pending';
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      tx.transactionNumber,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Chip(
                                    label: Text(status.toUpperCase()),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('Pelanggan: ${tx.customerName ?? '-'}'),
                              Text('Alamat: ${tx.deliveryAddress ?? '-'}'),
                              Text('No HP: ${tx.deliveryPhone ?? '-'}'),
                              const Divider(height: 20),
                              ...tx.items.map(
                                (item) => Text(
                                  '• ${Formatters.number(item.quantity)} ${item.unit} ${item.productName}',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Total Tagihan (${tx.paymentMethod.toUpperCase()}): ${Formatters.currency(tx.total)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                              const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (RegExp(r'https://maps\.google\.com/\?q=[^\s]+')
                                        .hasMatch(tx.deliveryAddress ?? ''))
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          final match = RegExp(
                                            r'https://maps\.google\.com/\?q=[^\s]+',
                                          ).firstMatch(tx.deliveryAddress!);
                                          if (match != null) {
                                            await launchUrl(
                                              Uri.parse(match.group(0)!),
                                              mode: LaunchMode
                                                  .externalApplication,
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.location_on_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Buka Maps'),
                                      ),
                                    if ((tx.deliveryPhone ?? '').isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        final wa = Formatters.formatPhoneForWa(
                                            tx.deliveryPhone!);
                                        await launchUrl(
                                          Uri.parse('https://wa.me/$wa'),
                                          mode: LaunchMode.externalApplication,
                                        );
                                      },
                                      icon: const Icon(Icons.chat, size: 16),
                                      label: const Text('Hubungi Pembeli'),
                                    ),
                                  if (status == 'pending')
                                    FilledButton.icon(
                                      onPressed: () async {
                                        await txProvider.updateDeliveryStatus(
                                          transactionId: tx.id,
                                          deliveryStatus: 'on_the_way',
                                        );
                                        await _loadDeliveries();
                                      },
                                      icon: const Icon(Icons.local_shipping,
                                          size: 16),
                                      label: const Text('Mulai Antar'),
                                    ),
                                  if (status == 'pending' ||
                                      status == 'on_the_way')
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                          backgroundColor: Colors.green),
                                      onPressed: () async {
                                        await txProvider.updateDeliveryStatus(
                                          transactionId: tx.id,
                                          deliveryStatus: 'delivered',
                                          markPaid: true,
                                        );
                                        await _loadDeliveries();
                                      },
                                      icon: const Icon(Icons.check_circle,
                                          size: 16),
                                      label: const Text('Selesai & Lunas'),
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
    );
  }
}
