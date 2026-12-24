import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/transaction_provider.dart';

class FinancialsTab extends StatefulWidget {
  const FinancialsTab({super.key});

  @override
  State<FinancialsTab> createState() => _FinancialsTabState();
}

class _FinancialsTabState extends State<FinancialsTab> {
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>().products;
    final transactions = context.watch<TransactionProvider>().transactions;
    final admin = context.watch<AdminProvider>();

    final inventoryValue = products.fold<double>(
      0,
      (sum, p) => sum + (p.purchasePrice * p.stock),
    );

    double revenue = 0;
    double cogs = 0;
    double operational = 0;
    double discrepancies = 0;
    double restock = 0;

    for (final tx in transactions) {
      if (tx.transactionStatus == 'cancelled') continue;
      final dt = tx.createdAt.toLocal();
      if (dt.month == _selectedMonth && dt.year == _selectedYear) {
        revenue += tx.total;
        for (final item in tx.items) {
          cogs += item.costPrice * item.quantity;
        }
      }
    }

    for (final c in admin.operationalCosts) {
      if (c.costDate.month == _selectedMonth &&
          c.costDate.year == _selectedYear) {
        operational += c.amount;
      }
    }

    for (final d in admin.discrepancies) {
      if (d.discrepancyDate.month == _selectedMonth &&
          d.discrepancyDate.year == _selectedYear) {
        discrepancies += d.difference;
      }
    }

    for (final r in admin.restockRecords) {
      final dt = r.createdAt.toLocal();
      if (dt.month == _selectedMonth && dt.year == _selectedYear) {
        restock += r.totalCost;
      }
    }

    final grossProfit = revenue - cogs;
    final netProfit = grossProfit + discrepancies - operational;
    final marginPct = revenue > 0 ? (netProfit / revenue) * 100 : 0.0;

    final years = List.generate(5, (i) => DateTime.now().year - 2 + i);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.blue.shade50,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nilai Persediaan Saat Ini',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Total nilai modal dari seluruh stok barang yang tersedia',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  Formatters.currency(inventoryValue),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    const Text(
                      'Laporan Keuangan Bulanan',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButton<int>(
                          value: _selectedMonth,
                          items: List.generate(
                            12,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('Bulan ${i + 1}'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedMonth = v);
                          },
                        ),
                        const SizedBox(width: 12),
                        DropdownButton<int>(
                          value: _selectedYear,
                          items: years
                              .map((y) => DropdownMenuItem(
                                    value: y,
                                    child: Text('$y'),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedYear = v);
                          },
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: () {
                            final csv = [
                              'Kategori,Jumlah',
                              'Total Penjualan,$revenue',
                              'Total HPP,$cogs',
                              'Laba Kotor,$grossProfit',
                              'Selisih Kasir,$discrepancies',
                              'Biaya Operasional,$operational',
                              'Biaya Restok,$restock',
                              'Laba Bersih,$netProfit',
                              'Margin (%),${marginPct.toStringAsFixed(2)}',
                            ].join('\n');
                            SharePlus.instance.share(
                              ShareParams(
                                text: csv,
                                subject:
                                    'Laporan_Keuangan_${_selectedYear}_$_selectedMonth.csv',
                              ),
                            );
                          },
                          icon: const Icon(Icons.download, size: 16),
                          label: const Text('Export CSV'),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 28),
                _row('Total Penjualan', Formatters.currency(revenue)),
                _row(
                  'Total HPP (Modal)',
                  '-${Formatters.currency(cogs)}',
                  color: Colors.red,
                ),
                _row(
                  'Laba Kotor',
                  Formatters.currency(grossProfit),
                  bold: true,
                  color: const Color(0xFF1D4ED8),
                ),
                const Divider(),
                _row(
                  'Selisih Kasir',
                  '${discrepancies >= 0 ? '+' : ''}${Formatters.currency(discrepancies)}',
                  color: discrepancies >= 0 ? Colors.green : Colors.red,
                ),
                _row(
                  'Biaya Operasional',
                  '-${Formatters.currency(operational)}',
                  color: Colors.red,
                ),
                _row(
                  'Biaya Restok (Arus Kas)',
                  '-${Formatters.currency(restock)}',
                  color: Colors.orange,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'LABA BERSIH AKHIR',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white60,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Formatters.currency(netProfit),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Margin: ${marginPct.toStringAsFixed(2)}%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: netProfit >= 0
                                  ? Colors.greenAccent
                                  : Colors.redAccent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Chip(
                            label: Text(
                              netProfit >= 0 ? 'SURPLUS' : 'DEFISIT',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(String label, String val, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
