import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/formatters.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/transaction_provider.dart';

class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({super.key});

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  String _period = 'month'; // day, week, month, year

  @override
  Widget build(BuildContext context) {
    final transactions = context
        .watch<TransactionProvider>()
        .transactions
        .where((t) => t.transactionStatus != 'cancelled')
        .toList();
    final opCosts = context.watch<AdminProvider>().operationalCosts;
    final store = context.watch<AuthProvider>().store;

    final now = DateTime.now();
    final productSales = <String, double>{};
    final driverDeliveries = <String, int>{};
    final cashierTxCounts = <String, int>{};
    final dailyProfit = <String, double>{};

    for (final tx in transactions) {
      final d = tx.createdAt.toLocal();
      final inPeriod = switch (_period) {
        'day' => d.year == now.year && d.month == now.month && d.day == now.day,
        'week' => d.isAfter(now.subtract(const Duration(days: 7))),
        'month' => d.year == now.year && d.month == now.month,
        _ => d.year == now.year,
      };

      if (inPeriod) {
        for (final item in tx.items) {
          productSales[item.productName] =
              (productSales[item.productName] ?? 0) + item.quantity;
        }
      }

      if (tx.orderType == 'delivery' && (tx.driverName ?? '').isNotEmpty) {
        driverDeliveries[tx.driverName!] =
            (driverDeliveries[tx.driverName!] ?? 0) + 1;
      }

      if (tx.cashierName.isNotEmpty) {
        cashierTxCounts[tx.cashierName] =
            (cashierTxCounts[tx.cashierName] ?? 0) + 1;
      }

      final dateKey = Formatters.isoDate(d);
      double txProfit = 0;
      for (final item in tx.items) {
        txProfit += (item.price - item.costPrice) * item.quantity;
      }
      dailyProfit[dateKey] = (dailyProfit[dateKey] ?? 0) + txProfit;
    }

    for (final c in opCosts) {
      final key = Formatters.isoDate(c.costDate);
      dailyProfit[key] = (dailyProfit[key] ?? 0) - c.amount;
    }

    final topProducts = productSales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top10 = topProducts.take(10).toList();

    final avgDailyProfit = dailyProfit.isEmpty
        ? 0.0
        : dailyProfit.values.reduce((a, b) => a + b) / dailyProfit.length;
    final initialInvestment = store?.initialInvestment ?? 0;
    final daysToBep =
        avgDailyProfit > 0 ? (initialInvestment / avgDailyProfit).ceil() : null;

    const dayNames = [
      '',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    final weekdaySums = <int, List<double>>{};
    for (final e in dailyProfit.entries) {
      final dt = DateTime.tryParse(e.key);
      if (dt != null) {
        weekdaySums.putIfAbsent(dt.weekday, () => []).add(e.value);
      }
    }
    int? bestDay;
    double bestDayAvg = double.negativeInfinity;
    weekdaySums.forEach((day, vals) {
      final avg = vals.reduce((a, b) => a + b) / vals.length;
      if (avg > bestDayAvg) {
        bestDayAvg = avg;
        bestDay = day;
      }
    });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
                  runSpacing: 8,
                  children: [
                    const Text(
                      'Analisa Produk Terlaris',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'day', label: Text('Hari')),
                        ButtonSegment(value: 'week', label: Text('Minggu')),
                        ButtonSegment(value: 'month', label: Text('Bulan')),
                        ButtonSegment(value: 'year', label: Text('Tahun')),
                      ],
                      selected: {_period},
                      onSelectionChanged: (s) =>
                          setState(() => _period = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (top10.isEmpty)
                  const SizedBox(
                    height: 180,
                    child: Center(
                      child: Text('Belum ada data penjualan pada periode ini.'),
                    ),
                  )
                else
                  SizedBox(
                    height: 240,
                    child: BarChart(
                      BarChartData(
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= top10.length) {
                                  return const SizedBox.shrink();
                                }
                                final name = top10[idx].key;
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    name.length > 8
                                        ? '${name.substring(0, 8)}..'
                                        : name,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          for (int i = 0; i < top10.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: top10[i].value,
                                  color: const Color(0xFF1D4ED8),
                                  width: 20,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6)),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final bepCard = Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimasi Balik Modal (BEP)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text('Modal Investasi: ${Formatters.currency(initialInvestment)}'),
                    Text('Rata-rata Laba Harian: ${Formatters.currency(avgDailyProfit)}'),
                    const Divider(),
                    Text(
                      daysToBep == null
                          ? 'Estimasi BEP: N/A'
                          : 'Estimasi Balik Modal: $daysToBep Hari',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),
            );

            final peakCard = Card(
              color: const Color(0xFFECFDF5),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Periode Keuntungan Maksimal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      bestDay != null
                          ? 'Hari Terbaik: ${dayNames[bestDay!]}'
                          : 'Belum ada data cukup',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (bestDay != null)
                      Text(
                        'Rata-rata Laba: ${Formatters.currency(bestDayAvg)}',
                      ),
                  ],
                ),
              ),
            );

            if (constraints.maxWidth >= 750) {
              return Row(
                children: [
                  Expanded(child: bepCard),
                  const SizedBox(width: 12),
                  Expanded(child: peakCard),
                ],
              );
            }
            return Column(
              children: [bepCard, const SizedBox(height: 12), peakCard],
            );
          },
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Analisa Kinerja Kasir & Driver',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                if (cashierTxCounts.isEmpty && driverDeliveries.isEmpty)
                  const Text('Belum ada data kinerja.')
                else ...[
                  if (cashierTxCounts.isNotEmpty) ...[
                    const Text('Transaksi per Kasir:',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ...cashierTxCounts.entries.map(
                      (e) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.person_outline),
                        title: Text(e.key),
                        trailing: Text('${e.value} transaksi',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                  if (driverDeliveries.isNotEmpty) ...[
                    const Divider(),
                    const Text('Pengiriman per Driver:',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ...driverDeliveries.entries.map(
                      (e) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(e.key),
                        trailing: Text('${e.value} pengiriman',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
