import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/product.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/product_provider.dart';

class RestockTab extends StatefulWidget {
  const RestockTab({super.key});

  @override
  State<RestockTab> createState() => _RestockTabState();
}

class _RestockTabState extends State<RestockTab> {
  String? _selectedProductId;
  final _totalCostCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _sellingPriceCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  // Karung / Kg calculator
  final _sacksCtrl = TextEditingController();
  final _weightPerSackCtrl = TextEditingController();
  final _pricePerSackCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _totalCostCtrl.dispose();
    _quantityCtrl.dispose();
    _sellingPriceCtrl.dispose();
    _noteCtrl.dispose();
    _sacksCtrl.dispose();
    _weightPerSackCtrl.dispose();
    _pricePerSackCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    final storeId = auth.profile?.storeId;
    if (storeId == null || _selectedProductId == null) return;

    final totalCost =
        double.tryParse(_totalCostCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final qty =
        double.tryParse(_quantityCtrl.text.replaceAll(',', '.')) ?? 0;
    final sellingPrice =
        double.tryParse(_sellingPriceCtrl.text.replaceAll(RegExp(r'\D'), '')) ??
            0;

    if (qty <= 0 || totalCost <= 0 || sellingPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lengkapi data restok dengan benar.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await context.read<AdminProvider>().recordRestock(
            storeId: storeId,
            productId: _selectedProductId!,
            quantity: qty,
            totalCost: totalCost,
            newSellingPrice: sellingPrice,
            note: _noteCtrl.text.trim(),
          );
      if (!mounted) return;
      await context
          .read<ProductProvider>()
          .loadProducts(storeId, isOnline: auth.isOnline);
      if (!mounted) return;

      _selectedProductId = null;
      _totalCostCtrl.clear();
      _quantityCtrl.clear();
      _sellingPriceCtrl.clear();
      _noteCtrl.clear();
      _sacksCtrl.clear();
      _weightPerSackCtrl.clear();
      _pricePerSackCtrl.clear();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Restok berhasil disimpan & stok produk diperbarui!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal restok: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context
        .watch<ProductProvider>()
        .products
        .where((p) => !p.isRental && p.category != 'jasa')
        .toList();
    final records = context.watch<AdminProvider>().restockRecords;
    final showCost = context.watch<AuthProvider>().store?.showCostPrice == true;

    ProductModel? selectedProduct;
    for (final p in products) {
      if (p.id == _selectedProductId) {
        selectedProduct = p;
        break;
      }
    }

    final totalCost =
        double.tryParse(_totalCostCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final qty =
        double.tryParse(_quantityCtrl.text.replaceAll(',', '.')) ?? 0;
    final sellPrice =
        double.tryParse(_sellingPriceCtrl.text.replaceAll(RegExp(r'\D'), '')) ??
            0;
    final unitCost = (qty > 0 && totalCost > 0) ? totalCost / qty : 0.0;
    final profitPct = (unitCost > 0 && sellPrice > 0)
        ? ((sellPrice - unitCost) / unitCost) * 100
        : 0.0;

    final formCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Input Restok Produk',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1D4ED8),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: selectedProduct?.id,
              decoration: const InputDecoration(labelText: 'Pilih Produk *'),
              items: products
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(
                        '${p.productName} (Stok: ${Formatters.number(p.stock)})',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _selectedProductId = v;
                final prod = products.firstWhere((p) => p.id == v);
                _sellingPriceCtrl.text = prod.sellingPrice.toStringAsFixed(0);
              }),
            ),
            const SizedBox(height: 12),
            if (showCost && selectedProduct?.unit == 'karung') ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Kalkulator Karung',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _sacksCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Karung', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _weightPerSackCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'Kg/Karung', isDense: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _pricePerSackCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Harga/Karung (Rp)', isDense: true),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        final s = double.tryParse(_sacksCtrl.text) ?? 0;
                        final w = double.tryParse(
                                _weightPerSackCtrl.text.replaceAll(',', '.')) ??
                            0;
                        final p = double.tryParse(_pricePerSackCtrl.text) ?? 0;
                        if (s > 0 && w > 0) {
                          setState(() {
                            _quantityCtrl.text = (s * w).toString();
                            _totalCostCtrl.text = (s * p).round().toString();
                          });
                        }
                      },
                      child: const Text('Hitung & Gunakan'),
                    ),
                  ],
                ),
              ),
            ],
            TextField(
              controller: _totalCostCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Total Biaya Restok (Rp) *'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _quantityCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Jumlah Stok Ditambahkan *'),
              onChanged: (_) => setState(() {}),
            ),
            if (unitCost > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'HPP Modal Satuan: ${Formatters.currency(unitCost)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _sellingPriceCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Harga Jual Baru (Rp) *'),
              onChanged: (_) => setState(() {}),
            ),
            if (unitCost > 0 && sellPrice > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: profitPct >= 0
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Estimasi Margin Keuntungan: ${profitPct.toStringAsFixed(2)}%',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: profitPct >= 0
                        ? Colors.green.shade800
                        : Colors.red.shade800,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(labelText: 'Catatan (Opsional)'),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSaving ? null : _submit,
              icon: const Icon(Icons.save),
              label: const Text('Simpan & Update Stok'),
            ),
          ],
        ),
      ),
    );

    final historyCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Riwayat Restok',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (records.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Belum ada riwayat restok.')),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: records.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final r = records[i];
                  return ListTile(
                    title: Text(
                      r.productName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${Formatters.dateOnly(r.createdAt)} • Qty: ${Formatters.number(r.quantity)} • Modal/item: ${Formatters.currency(r.purchasePrice)}',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Formatters.currency(r.totalCost),
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Profit ${r.profitPercentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 11,
                            color: r.profitPercentage >= 0
                                ? Colors.green
                                : Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 390, child: formCard),
                const SizedBox(width: 20),
                Expanded(child: historyCard),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [formCard, const SizedBox(height: 16), historyCard],
          ),
        );
      },
    );
  }
}
