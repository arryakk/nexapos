import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/formatters.dart';
import '../../models/driver.dart';
import '../../models/product.dart';
import '../../models/transaction.dart';
import '../../models/transaction_item.dart';

Future<double?> showWeightInputDialog(
  BuildContext context,
  ProductModel product,
) async {
  final ctrl = TextEditingController();
  String unit = product.sellInGram ? 'gram' : 'kg';

  final result = await showDialog<double>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final rawVal = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 0;
        final qtyKg = unit == 'gram' ? rawVal / 1000.0 : rawVal;
        final estPrice = qtyKg * product.effectivePrice;

        return AlertDialog(
          title: Text('Berat: ${product.productName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Stok tersedia: ${Formatters.number(product.stock)} kg',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Berat ($unit)',
                        hintText: '0.0',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'kg', label: Text('KG')),
                      ButtonSegment(value: 'gram', label: Text('Gram')),
                    ],
                    selected: {unit},
                    onSelectionChanged: (s) => setState(() => unit = s.first),
                  ),
                ],
              ),
              if (rawVal > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Konversi: ${Formatters.number(qtyKg)} kg'),
                      Text(
                        'Estimasi Harga: ${Formatters.currency(estPrice)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (qtyKg <= 0) return;
                Navigator.of(ctx).pop(qtyKg);
              },
              child: const Text('Tambahkan'),
            ),
          ],
        );
      },
    ),
  );
  ctrl.dispose();
  return result;
}

Future<RentalInfo?> showRentalInputDialog(
  BuildContext context,
  ProductModel product,
) async {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final periodUnit = product.rentalPeriodUnit ?? 'day';
  DateTime start = DateTime.now();
  DateTime end = start.add(
    periodUnit == 'hour' ? const Duration(hours: 1) : const Duration(days: 1),
  );

  final result = await showDialog<RentalInfo>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final diffMs = end.difference(start).inMilliseconds;
        final duration = diffMs <= 0
            ? 0
            : (periodUnit == 'hour'
                ? (diffMs / 3600000).ceil()
                : (diffMs / 86400000).ceil());
        final estCost = duration * product.effectivePrice;

        Future<void> pickDateTime(bool isStart) async {
          final current = isStart ? start : end;
          final date = await showDatePicker(
            context: ctx,
            initialDate: current,
            firstDate: DateTime(2024),
            lastDate: DateTime(2035),
          );
          if (date == null || !ctx.mounted) return;
          final time = await showTimePicker(
            context: ctx,
            initialTime: TimeOfDay.fromDateTime(current),
          );
          if (time == null) return;
          final picked = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
          setState(() {
            if (isStart) {
              start = picked;
            } else {
              end = picked;
            }
          });
        }

        return AlertDialog(
          title: Text('Sewa: ${product.productName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${Formatters.currency(product.effectivePrice)} / ${periodUnit == 'hour' ? 'Jam' : 'Hari'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Peminjam *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText:
                        'No. HP ${product.rentalRequirePhone ? '*' : '(Opsional)'}',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => pickDateTime(true),
                  icon: const Icon(Icons.schedule, size: 16),
                  label: Text('Mulai: ${Formatters.dateTime(start)}'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => pickDateTime(false),
                  icon: const Icon(Icons.event, size: 16),
                  label: Text('Selesai: ${Formatters.dateTime(end)}'),
                ),
                const SizedBox(height: 12),
                if (duration > 0)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Durasi: $duration ${periodUnit == 'hour' ? 'Jam' : 'Hari'}',
                        ),
                        Text(
                          'Estimasi Biaya: ${Formatters.currency(estCost)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                if (product.rentalRequirePhone &&
                    phoneCtrl.text.trim().isEmpty) {
                  return;
                }
                if (duration <= 0) return;
                Navigator.of(ctx).pop(
                  RentalInfo(
                    borrowerName: nameCtrl.text.trim(),
                    borrowerPhone: phoneCtrl.text.trim().isEmpty
                        ? null
                        : phoneCtrl.text.trim(),
                    startDate: start,
                    endDate: end,
                    duration: duration,
                    periodUnit: periodUnit,
                  ),
                );
              },
              child: const Text('Tambahkan'),
            ),
          ],
        );
      },
    ),
  );
  nameCtrl.dispose();
  phoneCtrl.dispose();
  return result;
}

class CheckoutInputResult {
  final String? customerName;
  final String orderType;
  final String paymentMethod;
  final double paymentAmount;
  final double deliveryFee;
  final DriverModel? driver;
  final String? deliveryAddress;
  final String? deliveryPhone;
  final Uint8List? qrisProofBytes;
  final String? note;

  const CheckoutInputResult({
    this.customerName,
    required this.orderType,
    required this.paymentMethod,
    required this.paymentAmount,
    required this.deliveryFee,
    this.driver,
    this.deliveryAddress,
    this.deliveryPhone,
    this.qrisProofBytes,
    this.note,
  });
}

Future<CheckoutInputResult?> showCheckoutModal(
  BuildContext context, {
  required double subtotal,
  required double manualDiscount,
  required List<DriverModel> drivers,
  required bool isOnline,
}) async {
  final customerCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final feeCtrl = TextEditingController();
  final paymentCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final picker = ImagePicker();

  String orderType = 'dine-in';
  String paymentMethod = 'cash';
  DriverModel? selectedDriver;
  Uint8List? qrisBytes;

  final result = await showDialog<CheckoutInputResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final feeVal = orderType == 'delivery'
            ? (double.tryParse(feeCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0)
            : 0.0;
        final total =
            (subtotal - manualDiscount + feeVal).clamp(0, double.infinity).toDouble();
        final cashPaid =
            double.tryParse(paymentCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
        final change = cashPaid - total;

        final canSubmit = () {
          if (orderType == 'delivery') {
            if (customerCtrl.text.trim().isEmpty ||
                addressCtrl.text.trim().isEmpty ||
                phoneCtrl.text.trim().isEmpty ||
                selectedDriver == null) {
              return false;
            }
          }
          if (paymentMethod == 'cash' && cashPaid < total) return false;
          if (paymentMethod == 'qris' && qrisBytes == null) return false;
          return true;
        }();

        return AlertDialog(
          title: const Text('Detail Pembayaran'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Tagihan',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          Formatters.currency(total),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'dine-in',
                        icon: Icon(Icons.storefront, size: 16),
                        label: Text('Di Tempat'),
                      ),
                      ButtonSegment(
                        value: 'delivery',
                        icon: Icon(Icons.local_shipping, size: 16),
                        label: Text('Pesan Antar'),
                      ),
                    ],
                    selected: {orderType},
                    onSelectionChanged: (s) {
                      setState(() {
                        orderType = s.first;
                        paymentMethod = orderType == 'delivery' ? 'cod' : 'cash';
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customerCtrl,
                    decoration: InputDecoration(
                      labelText: orderType == 'delivery'
                          ? 'Nama Pembeli *'
                          : 'Nama Pembeli (Opsional)',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (orderType == 'delivery') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: addressCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Alamat Pengiriman *'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration:
                          const InputDecoration(labelText: 'No. Telepon *'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: feeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Biaya Jasa Antar (Rp)',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<DriverModel>(
                      initialValue: selectedDriver,
                      decoration: const InputDecoration(labelText: 'Pilih Driver *'),
                      items: drivers
                          .map(
                            (d) => DropdownMenuItem(
                              value: d,
                              child: Text('${d.driverName} (${d.phone})'),
                            ),
                          )
                          .toList(),
                      onChanged: (d) => setState(() => selectedDriver = d),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Metode Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Tunai'),
                        selected: paymentMethod == 'cash',
                        onSelected: (_) =>
                            setState(() => paymentMethod = 'cash'),
                      ),
                      if (isOnline)
                        ChoiceChip(
                          label: const Text('QRIS'),
                          selected: paymentMethod == 'qris',
                          onSelected: (_) =>
                              setState(() => paymentMethod = 'qris'),
                        ),
                      if (orderType == 'delivery')
                        ChoiceChip(
                          label: const Text('COD'),
                          selected: paymentMethod == 'cod',
                          onSelected: (_) =>
                              setState(() => paymentMethod = 'cod'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (paymentMethod == 'cash') ...[
                    TextField(
                      controller: paymentCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nominal Uang Diterima (Rp) *',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (cashPaid > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${Formatters.terbilang(cashPaid)} Rupiah',
                          style: const TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    if (cashPaid >= total)
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Kembalian:'),
                            Text(
                              Formatters.currency(change),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (paymentMethod == 'qris') ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await picker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 1024,
                          imageQuality: 75,
                        );
                        if (picked != null) {
                          final bytes = await picked.readAsBytes();
                          setState(() => qrisBytes = bytes);
                        }
                      },
                      icon: const Icon(Icons.upload_file),
                      label: Text(
                        qrisBytes == null
                            ? 'Unggah Bukti Pembayaran QRIS *'
                            : 'Bukti QRIS Terpilih (Ganti)',
                      ),
                    ),
                    if (qrisBytes != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            qrisBytes!,
                            height: 140,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Transaksi (Opsional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: canSubmit
                  ? () => Navigator.of(ctx).pop(
                        CheckoutInputResult(
                          customerName: customerCtrl.text.trim(),
                          orderType: orderType,
                          paymentMethod: paymentMethod,
                          paymentAmount:
                              paymentMethod == 'cash' ? cashPaid : total,
                          deliveryFee: feeVal,
                          driver: selectedDriver,
                          deliveryAddress: addressCtrl.text.trim(),
                          deliveryPhone: phoneCtrl.text.trim(),
                          qrisProofBytes: qrisBytes,
                          note: noteCtrl.text.trim().isEmpty
                              ? null
                              : noteCtrl.text.trim(),
                        ),
                      )
                  : null,
              child: const Text('Konfirmasi Bayar'),
            ),
          ],
        );
      },
    ),
  );

  customerCtrl.dispose();
  addressCtrl.dispose();
  phoneCtrl.dispose();
  feeCtrl.dispose();
  paymentCtrl.dispose();
  noteCtrl.dispose();
  return result;
}

Future<Map<String, double>?> showReturnItemsDialog(
  BuildContext context,
  TransactionModel tx,
) async {
  final returnableItems = tx.items
      .where((i) => i.productCategory == 'barang' && i.availableForReturn > 0)
      .toList();

  if (returnableItems.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tidak Dapat Diretur'),
        content: const Text(
          'Tidak ada item kategori Barang yang tersedia untuk diretur pada transaksi ini.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return null;
  }

  final selectedQty = <String, double>{
    for (final item in returnableItems) item.id: 0,
  };

  return showDialog<Map<String, double>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        double grossRefund = 0;
        for (final item in returnableItems) {
          final q = selectedQty[item.id] ?? 0;
          grossRefund += item.price * q;
        }
        final adminCut = grossRefund * 0.1;
        final netRefund = grossRefund * 0.9;

        return AlertDialog(
          title: const Text('Retur Barang (Potongan Admin 10%)'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('No: ${tx.transactionNumber}'),
                  if (tx.deliveryFee > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '* Ongkos kirim (${Formatters.currency(tx.deliveryFee)}) tidak di-refund.',
                        style: const TextStyle(fontSize: 11, color: Colors.orange),
                      ),
                    ),
                  const SizedBox(height: 12),
                  ...returnableItems.map((item) {
                    final qty = selectedQty[item.id] ?? 0;
                    final step = item.unit == 'kg' ? 0.5 : 1.0;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.productName),
                      subtitle: Text(
                        'Tersedia: ${Formatters.number(item.availableForReturn)} ${item.unit} • ${Formatters.currency(item.price)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: qty > 0
                                ? () => setState(() {
                                      selectedQty[item.id] =
                                          (qty - step).clamp(0, item.availableForReturn);
                                    })
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            Formatters.number(qty),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: qty < item.availableForReturn
                                ? () => setState(() {
                                      selectedQty[item.id] =
                                          (qty + step).clamp(0, item.availableForReturn);
                                    })
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (grossRefund > 0) ...[
                    const Divider(),
                    Text('Total Barang: ${Formatters.currency(grossRefund)}'),
                    Text(
                      'Potongan Admin (10%): -${Formatters.currency(adminCut)}',
                      style: const TextStyle(color: Colors.red),
                    ),
                    Text(
                      'Refund Bersih: ${Formatters.currency(netRefund)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: grossRefund > 0
                  ? () => Navigator.of(ctx).pop(selectedQty)
                  : null,
              child: const Text('Proses Retur'),
            ),
          ],
        );
      },
    ),
  );
}
