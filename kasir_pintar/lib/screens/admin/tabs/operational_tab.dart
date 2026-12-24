import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/operational_cost.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/common/confirmation_dialog.dart';
import '../../../widgets/common/signed_storage_image.dart';

class OperationalTab extends StatefulWidget {
  const OperationalTab({super.key});

  @override
  State<OperationalTab> createState() => _OperationalTabState();
}

class _OperationalTabState extends State<OperationalTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _manualPicCtrl = TextEditingController();

  String? _editingId;
  DateTime _costDate = DateTime.now();
  String _picType = 'karyawan';
  String _selectedPic = '';
  Uint8List? _receiptBytes;
  String? _existingReceiptUrl;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _manualPicCtrl.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _editingId = null;
      _nameCtrl.clear();
      _amountCtrl.clear();
      _descCtrl.clear();
      _manualPicCtrl.clear();
      _costDate = DateTime.now();
      _picType = 'karyawan';
      _selectedPic = '';
      _receiptBytes = null;
      _existingReceiptUrl = null;
    });
  }

  void _edit(OperationalCostModel c) {
    setState(() {
      _editingId = c.id;
      _nameCtrl.text = c.costName;
      _amountCtrl.text = c.amount.toStringAsFixed(0);
      _descCtrl.text = c.description ?? '';
      _costDate = c.costDate;
      _picType = c.picType;
      _selectedPic = 'Lainnya';
      _manualPicCtrl.text = c.personInCharge;
      _existingReceiptUrl = c.receiptImageUrl;
      _receiptBytes = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;

    final pic =
        _selectedPic == 'Lainnya' ? _manualPicCtrl.text.trim() : _selectedPic;
    if (pic.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih atau masukkan nama PJ.')),
      );
      return;
    }

    final amount =
        double.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (amount <= 0) return;

    setState(() => _isSaving = true);
    try {
      await context.read<AdminProvider>().saveOperationalCost(
            id: _editingId,
            storeId: storeId,
            costName: _nameCtrl.text,
            amount: amount,
            description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text,
            personInCharge: pic,
            picType: _picType,
            receiptBytes: _receiptBytes,
            existingReceiptUrl: _existingReceiptUrl,
            costDate: _costDate,
          );
      if (!mounted) return;
      _reset();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Biaya operasional berhasil disimpan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final admin = context.watch<AdminProvider>();
    final storeId = auth.profile?.storeId ?? '';

    final filteredStaff = admin.staff.where((s) {
      if (_picType == 'driver') return s.roles.contains('driver');
      if (_picType == 'pemilik') return s.roles.contains('admin') || s.position == 'owner';
      return s.roles.contains('kasir') || s.roles.contains('pj');
    }).toList();

    final picOptions = <String>[
      ...filteredStaff.map((s) => s.employeeName),
      'Lainnya',
    ];
    if (_selectedPic.isEmpty || !picOptions.contains(_selectedPic)) {
      _selectedPic = picOptions.first;
    }

    final formCard = Card(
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
                    _editingId != null
                        ? 'Edit Pengeluaran'
                        : 'Tambah Pengeluaran',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  if (_editingId != null)
                    IconButton(
                      onPressed: _reset,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _costDate,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) setState(() => _costDate = picked);
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Tanggal: ${Formatters.isoDate(_costDate)}'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama / Keterangan Pengeluaran *',
                  hintText: 'Contoh: Bayar Listrik',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nominal (Rp) *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _picType,
                decoration: const InputDecoration(labelText: 'Jenis PJ'),
                items: const [
                  DropdownMenuItem(value: 'karyawan', child: Text('Karyawan')),
                  DropdownMenuItem(value: 'driver', child: Text('Driver')),
                  DropdownMenuItem(value: 'pemilik', child: Text('Pemilik')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _picType = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedPic,
                decoration: const InputDecoration(labelText: 'Nama PJ *'),
                items: picOptions
                    .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedPic = v);
                },
              ),
              if (_selectedPic == 'Lainnya') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _manualPicCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Nama PJ Manual *'),
                  validator: (v) =>
                      _selectedPic == 'Lainnya' && (v == null || v.trim().isEmpty)
                          ? 'Wajib diisi'
                          : null,
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                decoration:
                    const InputDecoration(labelText: 'Catatan Tambahan'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picker = ImagePicker();
                  final picked = await picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1024,
                    imageQuality: 75,
                  );
                  if (picked != null) {
                    final bytes = await picked.readAsBytes();
                    setState(() => _receiptBytes = bytes);
                  }
                },
                icon: const Icon(Icons.receipt_outlined),
                label: Text(
                  _receiptBytes == null && _existingReceiptUrl == null
                      ? 'Upload Bukti Nota (Opsional)'
                      : 'Bukti Nota Terpilih',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text('Simpan Pengeluaran'),
              ),
            ],
          ),
        ),
      ),
    );

    final listCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Daftar Pengeluaran Operasional (${admin.operationalCosts.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (admin.operationalCosts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Belum ada biaya operasional.')),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: admin.operationalCosts.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final c = admin.operationalCosts[i];
                  return ListTile(
                    title: Text(
                      c.costName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${Formatters.dateOnly(c.costDate)} • PJ: ${c.personInCharge} (${c.picType})',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          Formatters.currency(c.amount),
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (c.receiptImageUrl != null &&
                            c.receiptImageUrl!.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.image_outlined),
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => Dialog(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: SignedStorageImage(
                                    bucket: AppConstants.bucketReceiptProofs,
                                    pathOrUrl: c.receiptImageUrl!,
                                    height: 320,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(c),
                        ),
                        if (auth.profile?.canManageStore == true)
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () async {
                              final ok = await showAppConfirmDialog(
                                context,
                                title: 'Hapus Pengeluaran',
                                message: 'Yakin menghapus ${c.costName}?',
                              );
                              if (!ok || !mounted) return;
                              await admin.deleteOperationalCost(c.id, storeId);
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
                Expanded(child: listCard),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [formCard, const SizedBox(height: 16), listCard],
          ),
        );
      },
    );
  }
}
