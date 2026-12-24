import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/product.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../widgets/common/confirmation_dialog.dart';

class ProductsTab extends StatefulWidget {
  const ProductsTab({super.key});

  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _costPriceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _minStockCtrl = TextEditingController(text: '0');
  final _discountPctCtrl = TextEditingController();

  // Capital calculator controllers
  final _calcSacksCtrl = TextEditingController();
  final _calcWeightPerSackCtrl = TextEditingController();
  final _calcPricePerSackCtrl = TextEditingController();
  final _calcTotalCostCtrl = TextEditingController();
  final _calcTotalWeightCtrl = TextEditingController();
  final _calcNumItemsCtrl = TextEditingController();

  String? _editingId;
  String _category = 'barang';
  String _unit = 'pcs';
  bool _sellInGram = false;
  bool _isRental = false;
  String _rentalPeriodUnit = 'day';
  bool _rentalRequirePhone = false;
  DateTime? _discountValidUntil;
  String? _imageUrl;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _priceCtrl.dispose();
    _costPriceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _discountPctCtrl.dispose();
    _calcSacksCtrl.dispose();
    _calcWeightPerSackCtrl.dispose();
    _calcPricePerSackCtrl.dispose();
    _calcTotalCostCtrl.dispose();
    _calcTotalWeightCtrl.dispose();
    _calcNumItemsCtrl.dispose();
    super.dispose();
  }

  void _resetForm() {
    setState(() {
      _editingId = null;
      _nameCtrl.clear();
      _barcodeCtrl.clear();
      _priceCtrl.clear();
      _costPriceCtrl.clear();
      _stockCtrl.clear();
      _minStockCtrl.text = '0';
      _discountPctCtrl.clear();
      _calcSacksCtrl.clear();
      _calcWeightPerSackCtrl.clear();
      _calcPricePerSackCtrl.clear();
      _calcTotalCostCtrl.clear();
      _calcTotalWeightCtrl.clear();
      _calcNumItemsCtrl.clear();
      _category = 'barang';
      _unit = 'pcs';
      _sellInGram = false;
      _isRental = false;
      _rentalPeriodUnit = 'day';
      _rentalRequirePhone = false;
      _discountValidUntil = null;
      _imageUrl = null;
    });
  }

  void _startEdit(ProductModel p) {
    setState(() {
      _editingId = p.id;
      _nameCtrl.text = p.productName;
      _barcodeCtrl.text = p.barcode ?? '';
      _priceCtrl.text = p.sellingPrice.toStringAsFixed(0);
      _costPriceCtrl.text =
          p.purchasePrice > 0 ? p.purchasePrice.toStringAsFixed(0) : '';
      _stockCtrl.text = p.stock.toString();
      _minStockCtrl.text = p.minimumStock.toString();
      _category = p.category;
      _unit = p.unit;
      _sellInGram = p.sellInGram;
      _isRental = p.isRental;
      _rentalPeriodUnit = p.rentalPeriodUnit ?? 'day';
      _rentalRequirePhone = p.rentalRequirePhone;
      _discountPctCtrl.text =
          p.discountPercentage > 0 ? p.discountPercentage.toString() : '';
      _discountValidUntil = p.discountValidUntil;
      _imageUrl = p.imageUrl;
    });
  }

  Future<void> _pickAndUploadImage() async {
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 75,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    try {
      final url = await context.read<ProductProvider>().uploadProductImage(
            storeId: storeId,
            fileName: picked.name,
            bytes: bytes,
          );
      if (mounted) setState(() => _imageUrl = url);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal upload gambar: $e')),
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final storeId = auth.profile?.storeId;
    if (storeId == null) return;
    final store = auth.store;
    final allowedCategories = <String>[
      if (store?.enableBarang ?? true) 'barang',
      if (store?.enableJasa ?? true) 'jasa',
      if (store?.enableMakanan ?? true) 'makanan',
    ];
    if (allowedCategories.isEmpty) allowedCategories.add('barang');
    final effectiveCategory = allowedCategories.contains(_category)
        ? _category
        : allowedCategories.first;

    setState(() => _isSaving = true);
    try {
      final price = Formatters.parseRupiah(_priceCtrl.text);
      final costPrice = Formatters.parseRupiah(_costPriceCtrl.text);
      final stock = effectiveCategory == 'barang'
          ? (double.tryParse(_stockCtrl.text.replaceAll(',', '.')) ?? 0)
          : 0.0;
      final minStock = effectiveCategory == 'barang'
          ? (double.tryParse(_minStockCtrl.text.replaceAll(',', '.')) ?? 0)
          : 0.0;
      final discountPct = double.tryParse(_discountPctCtrl.text) ?? 0;

      final model = ProductModel(
        id: _editingId ?? '',
        storeId: storeId,
        productName: _nameCtrl.text.trim(),
        barcode: _barcodeCtrl.text.trim().isEmpty
            ? null
            : _barcodeCtrl.text.trim(),
        category: effectiveCategory,
        purchasePrice: costPrice,
        sellingPrice: price,
        stock: stock,
        minimumStock: minStock,
        unit: _unit,
        sellInGram: _unit == 'kg' && _sellInGram,
        isRental: effectiveCategory == 'jasa' && _isRental,
        rentalPeriodUnit:
            (effectiveCategory == 'jasa' && _isRental) ? _rentalPeriodUnit : null,
        rentalRequirePhone:
            (effectiveCategory == 'jasa' && _isRental) && _rentalRequirePhone,
        discountPercentage: discountPct,
        discountValidUntil: discountPct > 0
            ? (_discountValidUntil ??
                DateTime.now().add(const Duration(days: 30)))
            : null,
        imageUrl: _imageUrl,
      );

      await context
          .read<ProductProvider>()
          .saveProduct(model, isEdit: _editingId != null);
      if (!mounted) return;
      _resetForm();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk berhasil disimpan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan produk: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final prodProvider = context.watch<ProductProvider>();
    final store = auth.store;
    final storeId = auth.profile?.storeId ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final formCard = _buildFormCard(store);
        final listCard = _buildListCard(prodProvider, store, storeId);

        if (isWide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 390, child: formCard),
                const SizedBox(width: 20),
                Expanded(child: listCard),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              formCard,
              const SizedBox(height: 16),
              listCard,
            ],
          ),
        );
      },
    );
  }

  Widget _buildFormCard(dynamic store) {
    final showCost = store?.showCostPrice == true;
    final showSellingOptions = store?.showSellingOptions == true;
    final enableBarang = store?.enableBarang ?? true;
    final enableJasa = store?.enableJasa ?? true;
    final enableMakanan = store?.enableMakanan ?? true;
    final allowedCategories = <String>[
      if (enableBarang) 'barang',
      if (enableJasa) 'jasa',
      if (enableMakanan) 'makanan',
    ];
    if (allowedCategories.isEmpty) allowedCategories.add('barang');
    final activeCategory = allowedCategories.contains(_category)
        ? _category
        : allowedCategories.first;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _editingId != null ? 'Edit Produk' : 'Tambah Produk',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  if (_editingId != null)
                    IconButton(
                      onPressed: _resetForm,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Produk *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _barcodeCtrl,
                decoration:
                    const InputDecoration(labelText: 'Barcode (Opsional)'),
              ),
              const SizedBox(height: 12),
              const Text('Tipe Produk *',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: [
                  if (enableBarang || allowedCategories.first == 'barang')
                    const ButtonSegment(value: 'barang', label: Text('Barang')),
                  if (enableJasa)
                    const ButtonSegment(value: 'jasa', label: Text('Jasa')),
                  if (enableMakanan)
                    const ButtonSegment(value: 'makanan', label: Text('Makanan')),
                ],
                selected: {activeCategory},
                onSelectionChanged: (s) {
                  setState(() {
                    _category = s.first;
                    if (_category == 'makanan') {
                      _unit = 'porsi';
                    } else {
                      _unit = 'pcs';
                    }
                  });
                },
              ),
              if (activeCategory == 'jasa') ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Jasa Peminjaman / Rental'),
                  value: _isRental,
                  onChanged: (v) => setState(() {
                    _isRental = v;
                    if (v) {
                      _unit = _rentalPeriodUnit == 'hour' ? 'jam' : 'hari';
                    }
                  }),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_isRental) ...[
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'hour', label: Text('Per Jam')),
                      ButtonSegment(value: 'day', label: Text('Per Hari')),
                    ],
                    selected: {_rentalPeriodUnit},
                    onSelectionChanged: (s) => setState(() {
                      _rentalPeriodUnit = s.first;
                      _unit = s.first == 'hour' ? 'jam' : 'hari';
                    }),
                  ),
                  CheckboxListTile(
                    value: _rentalRequirePhone,
                    onChanged: (v) =>
                        setState(() => _rentalRequirePhone = v ?? false),
                    title: const Text('Wajib No. HP Peminjam'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: activeCategory == 'jasa' && _isRental
                      ? 'Biaya Sewa / ${_rentalPeriodUnit == 'hour' ? 'Jam' : 'Hari'} (Rp) *'
                      : (_unit == 'kg'
                          ? 'Harga Jual / Kg (Rp) *'
                          : 'Harga Jual (Rp) *'),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                  if (Formatters.parseRupiah(v) <= 0) {
                    return 'Masukkan harga lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _costPriceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Modal / Beli (Rp)',
                ),
              ),
              if (showSellingOptions &&
                  _unit == 'kg' &&
                  activeCategory == 'barang')
                SwitchListTile(
                  title: const Text('Opsi Jual per Gram'),
                  value: _sellInGram,
                  onChanged: (v) => setState(() => _sellInGram = v),
                  contentPadding: EdgeInsets.zero,
                ),
              if (showCost &&
                  activeCategory == 'barang' &&
                  (_unit == 'kg' || _unit == 'karung')) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Kalkulator Modal',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_unit == 'karung') ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _calcSacksCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Karung',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _calcWeightPerSackCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Kg/Karung',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _calcPricePerSackCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Harga/Karung (Rp)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () {
                            final sacks =
                                double.tryParse(_calcSacksCtrl.text) ?? 0;
                            final w = double.tryParse(_calcWeightPerSackCtrl
                                    .text
                                    .replaceAll(',', '.')) ??
                                0;
                            final p = double.tryParse(
                                    _calcPricePerSackCtrl.text) ??
                                0;
                            if (sacks > 0 && w > 0) {
                              final totalW = sacks * w;
                              final unitCost = ((sacks * p) / totalW).round();
                              _costPriceCtrl.text = unitCost.toString();
                              _stockCtrl.text = totalW.toString();
                            }
                          },
                          child: const Text('Hitung Modal & Stok'),
                        ),
                      ] else ...[
                        TextField(
                          controller: _calcTotalCostCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Total Biaya (Rp)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _calcTotalWeightCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Total Berat (Kg)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _calcNumItemsCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Banyak Pcs',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () {
                            final cost =
                                double.tryParse(_calcTotalCostCtrl.text) ?? 0;
                            final qty = double.tryParse(_calcTotalWeightCtrl
                                        .text
                                        .replaceAll(',', '.')) ??
                                double.tryParse(_calcNumItemsCtrl.text) ??
                                0;
                            if (cost > 0 && qty > 0) {
                              _costPriceCtrl.text =
                                  (cost / qty).round().toString();
                            }
                          },
                          child: const Text('Hitung Modal Satuan'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (activeCategory == 'barang') ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(labelText: 'Stok *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Wajib' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        decoration: const InputDecoration(labelText: 'Satuan'),
                        items: AppConstants.productUnits
                            .map((u) =>
                                DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _minStockCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Batas Stok Minimum',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (_imageUrl != null && _imageUrl!.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        _imageUrl!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickAndUploadImage,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(_imageUrl == null
                          ? 'Upload Foto Produk'
                          : 'Ganti Foto Produk'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _discountPctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Diskon (%)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _discountValidUntil ??
                              DateTime.now().add(const Duration(days: 30)),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setState(() => _discountValidUntil = picked);
                        }
                      },
                      child: Text(
                        _discountValidUntil == null
                            ? 'Berlaku s/d'
                            : Formatters.isoDate(_discountValidUntil!),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: const Icon(Icons.save),
                label: Text(_editingId != null
                    ? 'Simpan Perubahan'
                    : 'Simpan Produk'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListCard(
    ProductProvider prodProvider,
    dynamic store,
    String storeId,
  ) {
    final showCost = store?.showCostPrice == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Daftar Produk (${prodProvider.products.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (prodProvider.isLoading && prodProvider.products.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (prodProvider.products.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Belum ada produk.')),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: prodProvider.products.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final p = prodProvider.products[i];
                  final loss =
                      p.purchasePrice > 0 && p.sellingPrice < p.purchasePrice;
                  return ListTile(
                    leading: p.imageUrl != null && p.imageUrl!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              p.imageUrl!,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.inventory_2),
                            ),
                          )
                        : const CircleAvatar(child: Icon(Icons.inventory_2)),
                    title: Text(
                      p.productName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          'Jual: ${Formatters.currency(p.sellingPrice)}/${p.unit}',
                          style: TextStyle(
                            color: loss ? Colors.red : Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (showCost)
                          Text('Modal: ${Formatters.currency(p.purchasePrice)}'),
                        Text(
                          p.category == 'jasa'
                              ? 'Jasa'
                              : 'Stok: ${Formatters.number(p.stock)}',
                          style: TextStyle(
                            color: p.isLowStock ? Colors.orange : Colors.blueGrey,
                          ),
                        ),
                        if (p.discountPercentage > 0)
                          Text(
                            'Diskon ${p.discountPercentage.toStringAsFixed(0)}%',
                            style: const TextStyle(color: Colors.orange),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined,
                              color: Color(0xFF1D4ED8)),
                          onPressed: () => _startEdit(p),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          onPressed: () async {
                            final ok = await showAppConfirmDialog(
                              context,
                              title: 'Hapus Produk',
                              message:
                                  'Yakin ingin menghapus ${p.productName}?',
                            );
                            if (!ok || !mounted) return;
                            await prodProvider.deleteProduct(
                              productId: p.id,
                              storeId: storeId,
                            );
                          },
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
  }
}
