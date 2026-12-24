import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/transaction_provider.dart';
import '../../../services/backup_service.dart';
import '../../../widgets/common/confirmation_dialog.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final BackupService _backupService = BackupService();
  final _ownerNameCtrl = TextEditingController();
  final _storeNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _confirmResetCtrl = TextEditingController();

  bool _showCostPrice = false;
  bool _showSellingOptions = false;
  bool _enableBarang = true;
  bool _enableJasa = true;
  bool _enableMakanan = true;
  double _initialInvestment = 0;
  bool _initialized = false;
  bool _isSaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.watch<AuthProvider>().store;
    if (store != null && !_initialized) {
      _ownerNameCtrl.text = store.ownerName;
      _storeNameCtrl.text = store.storeName;
      _addressCtrl.text = store.storeAddress;
      _phoneCtrl.text = store.phone;
      _showCostPrice = store.showCostPrice;
      _showSellingOptions = store.showSellingOptions;
      _enableBarang = store.enableBarang;
      _enableJasa = store.enableJasa;
      _enableMakanan = store.enableMakanan;
      _initialInvestment = store.initialInvestment;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _ownerNameCtrl.dispose();
    _storeNameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _confirmResetCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    final auth = context.read<AuthProvider>();
    final store = auth.store;
    if (store == null) return;

    setState(() => _isSaving = true);
    try {
      await auth.updateStoreSettings(
        store.copyWith(
          ownerName: _ownerNameCtrl.text.trim(),
          storeName: _storeNameCtrl.text.trim(),
          storeAddress: _addressCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          showCostPrice: _showCostPrice,
          showSellingOptions: _showSellingOptions,
          enableBarang: _enableBarang,
          enableJasa: _enableJasa,
          enableMakanan: _enableMakanan,
          initialInvestment: _initialInvestment,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan toko berhasil disimpan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan pengaturan: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addCapitalDialog() async {
    final ctrl = TextEditingController();
    final added = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Modal Investasi'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Nominal Tambahan (Rp)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final val =
                  double.tryParse(ctrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
              Navigator.of(ctx).pop(val);
            },
            child: const Text('Tambahkan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (added != null && added > 0) {
      setState(() => _initialInvestment += added);
      await _saveSettings();
    }
  }

  Future<void> _exportBackup() async {
    final auth = context.read<AuthProvider>();
    final store = auth.store;
    if (store == null) return;

    final jsonStr = await _backupService.exportStoreBackupJson(
      store: store,
      products: context.read<ProductProvider>().products,
      transactions: context.read<TransactionProvider>().transactions,
      restockRecords: context.read<AdminProvider>().restockRecords,
      operationalCosts: context.read<AdminProvider>().operationalCosts,
      discrepancies: context.read<AdminProvider>().discrepancies,
    );

    await SharePlus.instance.share(
      ShareParams(
        text: jsonStr,
        subject:
            'backup-kasir-pintar-${Formatters.isoDate(DateTime.now())}.json',
      ),
    );
  }

  Future<void> _importBackup() async {
    final auth = context.read<AuthProvider>();
    final prodProvider = context.read<ProductProvider>();
    final txProvider = context.read<TransactionProvider>();
    final adminProvider = context.read<AdminProvider>();
    final storeId = auth.profile?.storeId;
    if (storeId == null) return;

    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    try {
      final rawJson = utf8.decode(bytes);

      final res = await _backupService.importBackupJson(
        rawJson: rawJson,
        targetStoreId: storeId,
        existingProducts: prodProvider.products,
        existingTransactions: txProvider.transactions,
      );

      await Future.wait([
        prodProvider.loadProducts(storeId),
        txProvider.loadTransactions(storeId: storeId),
        adminProvider.loadAll(storeId),
      ]);

      if (!mounted) return;
      await showAppConfirmDialog(
        context,
        title: 'Import Backup Selesai',
        message:
            'Produk: ${res.importedProducts}\nTransaksi: ${res.importedTransactions}\nBiaya Operasional: ${res.importedCosts}\nSelisih: ${res.importedDiscrepancies}\nDuplikat Dilewati: ${res.skippedDuplicates}',
        confirmColor: Colors.green,
        icon: Icons.check_circle_outline,
        isAlert: true,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isOwner = auth.profile?.isOwner == true;
    final storeId = auth.profile?.storeId ?? '';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Pengaturan Toko',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _ownerNameCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Nama Pemilik'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _storeNameCtrl,
                      decoration: const InputDecoration(labelText: 'Nama Toko'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressCtrl,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Alamat Toko'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      decoration:
                          const InputDecoration(labelText: 'No. Telepon Toko'),
                    ),
                    const Divider(height: 28),
                    SwitchListTile(
                      value: _showCostPrice,
                      onChanged: (v) => setState(() => _showCostPrice = v),
                      title: const Text('Aktifkan Kalkulator Modal & HPP'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    SwitchListTile(
                      value: _showSellingOptions,
                      onChanged: (v) => setState(() => _showSellingOptions = v),
                      title: const Text('Aktifkan Opsi Jual per Gram'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    const Divider(),
                    const Text('Kategori Produk Aktif',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    CheckboxListTile(
                      value: _enableBarang,
                      onChanged: (v) =>
                          setState(() => _enableBarang = v ?? true),
                      title: const Text('Barang'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    CheckboxListTile(
                      value: _enableJasa,
                      onChanged: (v) => setState(() => _enableJasa = v ?? true),
                      title: const Text('Jasa / Rental'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    CheckboxListTile(
                      value: _enableMakanan,
                      onChanged: (v) =>
                          setState(() => _enableMakanan = v ?? true),
                      title: const Text('Makanan'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Modal Investasi Saat Ini'),
                            Text(
                              Formatters.currency(_initialInvestment),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        FilledButton.tonal(
                          onPressed: _addCapitalDialog,
                          child: const Text('Tambah Modal'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _saveSettings,
                      icon: const Icon(Icons.save),
                      label: const Text('Simpan Pengaturan'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Backup & Restore Data (JSON)',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ekspor & pulihkan data operasional toko tanpa password atau kredensial rahasia. Pencegahan duplikasi aktif.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _exportBackup,
                            style: FilledButton.styleFrom(
                                backgroundColor: Colors.green),
                            icon: const Icon(Icons.file_download_outlined),
                            label: const Text('Backup JSON'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _importBackup,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('Import JSON'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (isOwner) ...[
              const SizedBox(height: 16),
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Zona Berbahaya (Khusus Owner)',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _confirmResetCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Ketik "confirm" untuk mengaktifkan reset',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                        ),
                        onPressed: _confirmResetCtrl.text.trim() == 'confirm'
                            ? () async {
                                final adminProvider =
                                    context.read<AdminProvider>();
                                final txProvider =
                                    context.read<TransactionProvider>();
                                final ok = await showAppConfirmDialog(
                                  context,
                                  title: 'Reset Data Transaksi',
                                  message:
                                      'Semua riwayat transaksi toko ini akan dihapus permanen. Lanjutkan?',
                                );
                                if (!ok || !mounted) return;
                                await adminProvider
                                    .clearStoreTransactions(storeId);
                                if (!mounted) return;
                                await txProvider.loadTransactions(
                                    storeId: storeId);
                                _confirmResetCtrl.clear();
                                setState(() {});
                              }
                            : null,
                        icon: const Icon(Icons.delete_forever),
                        label: const Text('Reset Data Transaksi Toko'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
