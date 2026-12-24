import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/discrepancy.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/common/confirmation_dialog.dart';

class DiscrepanciesTab extends StatefulWidget {
  const DiscrepanciesTab({super.key});

  @override
  State<DiscrepanciesTab> createState() => _DiscrepanciesTabState();
}

class _DiscrepanciesTabState extends State<DiscrepanciesTab> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String? _editingId;
  DateTime _date = DateTime.now();
  String _type = 'minus';
  bool _isSaving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _editingId = null;
      _amountCtrl.clear();
      _noteCtrl.clear();
      _date = DateTime.now();
      _type = 'minus';
    });
  }

  void _edit(DiscrepancyModel d) {
    setState(() {
      _editingId = d.id;
      _date = d.discrepancyDate;
      _type = d.difference >= 0 ? 'plus' : 'minus';
      _amountCtrl.text = d.difference.abs().toStringAsFixed(0);
      _noteCtrl.text = d.note;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final storeId = context.read<AuthProvider>().profile?.storeId;
    if (storeId == null) return;

    final raw =
        double.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (raw <= 0) return;

    final diff = _type == 'minus' ? -raw : raw;
    setState(() => _isSaving = true);
    try {
      await context.read<AdminProvider>().saveDiscrepancy(
            id: _editingId,
            storeId: storeId,
            difference: diff,
            note: _noteCtrl.text,
            discrepancyDate: _date,
          );
      if (!mounted) return;
      _reset();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selisih kasir berhasil disimpan.')),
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
    final admin = context.watch<AdminProvider>();
    final storeId = context.watch<AuthProvider>().profile?.storeId ?? '';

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
                    _editingId != null ? 'Edit Selisih' : 'Catat Selisih Kasir',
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
                    initialDate: _date,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Tanggal: ${Formatters.isoDate(_date)}'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Jenis Selisih'),
                items: const [
                  DropdownMenuItem(
                    value: 'plus',
                    child: Text('Plus (Uang Lebih)'),
                  ),
                  DropdownMenuItem(
                    value: 'minus',
                    child: Text('Minus (Uang Kurang)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _type = v);
                },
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
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Keterangan / Nama Kasir *',
                  hintText: 'Contoh: Kasir Budi',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text('Simpan Selisih'),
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
              'Daftar Selisih Kasir (${admin.discrepancies.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (admin.discrepancies.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Belum ada data selisih kasir.')),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: admin.discrepancies.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final d = admin.discrepancies[i];
                  final isPlus = d.difference >= 0;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          isPlus ? Colors.green.shade50 : Colors.red.shade50,
                      child: Icon(
                        isPlus ? Icons.add : Icons.remove,
                        color: isPlus ? Colors.green : Colors.red,
                      ),
                    ),
                    title: Text(d.note),
                    subtitle: Text(Formatters.dateOnly(d.discrepancyDate)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${isPlus ? '+' : '-'}${Formatters.currency(d.difference.abs())}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isPlus ? Colors.green : Colors.red,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(d),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          onPressed: () async {
                            final ok = await showAppConfirmDialog(
                              context,
                              title: 'Hapus Selisih',
                              message: 'Yakin menghapus catatan selisih ini?',
                            );
                            if (!ok || !mounted) return;
                            await admin.deleteDiscrepancy(d.id, storeId);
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
