import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final NumberFormat _currencyFmt = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String currency(num amount) => _currencyFmt.format(amount);

  /// Parse input harga Rupiah (mendukung pemisah ribuan '.' seperti 15.000 / 1.500.000).
  static double parseRupiah(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'[^\d.,]'), '');
    if (s.isEmpty) return 0;

    // Jika ada koma di belakang dengan 1-2 digit (format desimal ID: 15.000,50)
    if (RegExp(r',\d{1,2}$').hasMatch(s)) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(s) ?? 0;
    }

    // Hapus koma pemisah ribuan (15,000)
    s = s.replaceAll(',', '');

    // Jika ada lebih dari 1 titik (1.500.000) atau tepat 3 digit setelah titik (15.000),
    // anggap titik sebagai pemisah ribuan Rupiah.
    final dotCount = '.'.allMatches(s).length;
    if (dotCount > 1 || RegExp(r'\.\d{3}$').hasMatch(s)) {
      s = s.replaceAll('.', '');
    }

    return double.tryParse(s) ?? 0;
  }

  static String number(num value) {
    if (value == value.roundToDouble()) {
      return NumberFormat('#,##0', 'id_ID').format(value);
    }
    return NumberFormat('#,##0.###', 'id_ID').format(value);
  }

  static String dateTime(DateTime dt) =>
      DateFormat('dd MMM yyyy HH:mm').format(dt.toLocal());

  static String dateOnly(DateTime dt) =>
      DateFormat('dd MMM yyyy').format(dt.toLocal());

  static String timeOnly(DateTime dt) =>
      DateFormat('HH:mm').format(dt.toLocal());

  static String isoDate(DateTime dt) =>
      DateFormat('yyyy-MM-dd').format(dt.toLocal());

  static String formatPhoneForWa(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    return digits;
  }

  static double calculateDiscountedPrice(
    double price, {
    double discountPercentage = 0,
    DateTime? validUntil,
  }) {
    if (discountPercentage <= 0) return price;
    if (validUntil != null) {
      final today = DateTime.now();
      final todayDate = DateTime(today.year, today.month, today.day);
      final expiry = DateTime(validUntil.year, validUntil.month, validUntil.day);
      if (expiry.isBefore(todayDate)) {
        return price;
      }
    }
    return price - (price * (discountPercentage / 100.0));
  }

  /// Konversi angka nominal rupiah menjadi kalimat Terbilang Bahasa Indonesia.
  static String terbilang(num angka) {
    const bilangan = [
      '',
      'Satu',
      'Dua',
      'Tiga',
      'Empat',
      'Lima',
      'Enam',
      'Tujuh',
      'Delapan',
      'Sembilan',
      'Sepuluh',
      'Sebelas',
    ];

    final intVal = angka.floor();
    if (intVal == 0) return 'Nol';
    if (intVal < 0) return 'Minus ${terbilang(intVal.abs())}';

    String helper(int n) {
      if (n < 12) return bilangan[n];
      if (n < 20) return '${helper(n - 10)} Belas';
      if (n < 100) return '${helper(n ~/ 10)} Puluh ${helper(n % 10)}';
      if (n < 200) return 'Seratus ${helper(n - 100)}';
      if (n < 1000) return '${helper(n ~/ 100)} Ratus ${helper(n % 100)}';
      if (n < 2000) return 'Seribu ${helper(n - 1000)}';
      if (n < 1000000) return '${helper(n ~/ 1000)} Ribu ${helper(n % 1000)}';
      if (n < 1000000000) {
        return '${helper(n ~/ 1000000)} Juta ${helper(n % 1000000)}';
      }
      if (n < 1000000000000) {
        return '${helper(n ~/ 1000000000)} Miliar ${helper(n % 1000000000)}';
      }
      return 'Angka terlalu besar';
    }

    return helper(intVal).replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
