import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasir_pintar/core/constants/app_constants.dart';
import 'package:kasir_pintar/core/router/app_router.dart';
import 'package:kasir_pintar/core/theme/app_theme.dart';
import 'package:kasir_pintar/core/utils/formatters.dart';
import 'package:kasir_pintar/models/product.dart';
import 'package:kasir_pintar/providers/admin_provider.dart';
import 'package:kasir_pintar/providers/auth_provider.dart';
import 'package:kasir_pintar/providers/chat_provider.dart';
import 'package:kasir_pintar/providers/product_provider.dart';
import 'package:kasir_pintar/providers/transaction_provider.dart';
import 'package:kasir_pintar/screens/admin/admin_dashboard_screen.dart';
import 'package:kasir_pintar/screens/auth/login_screen.dart';
import 'package:kasir_pintar/screens/cashier/pos_screen.dart';
import 'package:kasir_pintar/screens/customer/customer_dashboard_screen.dart';
import 'package:kasir_pintar/screens/customer/customer_profile_tab.dart';
import 'package:kasir_pintar/screens/welcome/welcome_screen.dart';
import 'package:provider/provider.dart';

void main() {
  group('Formatters', () {
    test('calculates active discount correctly', () {
      final price = Formatters.calculateDiscountedPrice(
        10000,
        discountPercentage: 10,
        validUntil: DateTime(2099, 12, 31),
      );
      expect(price, 9000);
    });

    test('ignores expired discount', () {
      final price = Formatters.calculateDiscountedPrice(
        10000,
        discountPercentage: 25,
        validUntil: DateTime(2020, 1, 1),
      );
      expect(price, 10000);
    });

    test('formats WhatsApp phone number', () {
      expect(Formatters.formatPhoneForWa('08123456789'), '628123456789');
    });

    test('converts number to terbilang', () {
      expect(Formatters.terbilang(1000), 'Seribu');
      expect(Formatters.terbilang(15500), 'Lima Belas Ribu Lima Ratus');
    });
  });

  group('AppRouter Role Redirect', () {
    test('maps every role to its dedicated dashboard', () {
      expect(AppRouter.homeRouteForRole(AppConstants.roleOwner), '/owner');
      expect(AppRouter.homeRouteForRole(AppConstants.roleAdmin), '/admin');
      expect(AppRouter.homeRouteForRole(AppConstants.roleKasir), '/kasir');
      expect(AppRouter.homeRouteForRole(AppConstants.roleDriver), '/driver');
      expect(AppRouter.homeRouteForRole(AppConstants.rolePj), '/pj');
      expect(AppRouter.homeRouteForRole(AppConstants.roleCustomer), '/customer');
    });
  });

  group('TransactionProvider Cart Logic', () {
    test('adds product, enforces stock limit, and calculates subtotal', () {
      final provider = TransactionProvider();
      final product = ProductModel(
        id: 'prod-1',
        storeId: 'store-1',
        productName: 'Beras 5kg',
        category: 'barang',
        sellingPrice: 65000,
        purchasePrice: 55000,
        stock: 2,
        unit: 'pcs',
      );

      expect(provider.addProductToCart(product), isNull);
      expect(provider.addProductToCart(product), isNull);
      expect(provider.addProductToCart(product), isNotNull); // exceeds stock 2

      expect(provider.cart.length, 1);
      expect(provider.cart.first.quantity, 2);
      expect(provider.cartSubtotal, 130000);
    });
  });

  group('AppTheme ChoiceChip Contrast', () {
    testWidgets('uses readable non-white label colors for selected and unselected chips',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Row(
              children: [
                ChoiceChip(
                  label: const Text('Semua'),
                  selected: true,
                  onSelected: (_) {},
                ),
                ChoiceChip(
                  label: const Text('Barang'),
                  selected: false,
                  onSelected: (_) {},
                ),
                FilterChip(
                  label: const Text('Kasir'),
                  selected: true,
                  onSelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      final selectedStyle = DefaultTextStyle.of(
        tester.element(find.text('Semua')),
      ).style;
      final unselectedStyle = DefaultTextStyle.of(
        tester.element(find.text('Barang')),
      ).style;
      final filterSelectedStyle = DefaultTextStyle.of(
        tester.element(find.text('Kasir')),
      ).style;

      expect(selectedStyle.color, AppTheme.primaryBlue);
      expect(unselectedStyle.color, AppTheme.inkPrimary);
      expect(filterSelectedStyle.color, isNot(Colors.white));
      expect(filterSelectedStyle.color, isNotNull);
    });
  });

  group('NexaPos Branding & LoginScreen', () {
    testWidgets('uses NexaPos branding and validates login form cleanly',
        (tester) async {
      expect(AppConstants.appName, 'NexaPos');

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke NexaPos'), findsOneWidget);
      expect(find.text('Masuk Sekarang'), findsOneWidget);

      await tester.tap(find.text('Masuk Sekarang'));
      await tester.pumpAndSettle();

      expect(find.text('Masukkan alamat email yang valid'), findsOneWidget);
      expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);
    });
  });

  group('CustomerProfileTab', () {
    testWidgets('renders edit profile form and security actions', (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: CustomerProfileTab(onLogout: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Informasi Pribadi'), findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsOneWidget);
      expect(find.text('Kirim Link Reset Kata Sandi'), findsOneWidget);
      expect(find.text('Keluar dari Akun'), findsOneWidget);
    });
  });

  group('Dashboard Screens & SmoothTabSwitcher', () {
    Widget wrapWithProviders(Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => TransactionProvider()),
          ChangeNotifierProvider(create: (_) => AdminProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: child,
        ),
      );
    }

    testWidgets('WelcomeScreen renders NexaPos without role chips',
        (tester) async {
      await tester.pumpWidget(wrapWithProviders(const WelcomeScreen()));
      await tester.pumpAndSettle();
      expect(find.text('NexaPos'), findsOneWidget);
      expect(find.text('Customer'), findsNothing);
    });

    testWidgets('CustomerDashboardScreen switches all 4 tabs cleanly',
        (tester) async {
      await tester.pumpWidget(
        wrapWithProviders(const CustomerDashboardScreen()),
      );
      await tester.pumpAndSettle();

      // Switch tabs rapidly and completely
      await tester.tap(find.text('Pesanan Saya').first);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Chat Kasir').first);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Profil Saya').first);
      await tester.pumpAndSettle();

      expect(find.text('Informasi Pribadi'), findsOneWidget);

      await tester.tap(find.text('Katalog Toko').first);
      await tester.pumpAndSettle();
    });

    testWidgets('PosScreen and AdminDashboardScreen switch tabs cleanly',
        (tester) async {
      await tester.pumpWidget(wrapWithProviders(const PosScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pesanan Masuk').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat Pelanggan').first);
      await tester.pumpAndSettle();

      await tester.pumpWidget(wrapWithProviders(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Staff').first);
      await tester.pumpAndSettle();
      final chatTab = find.text('Chat Pelanggan').first;
      await tester.ensureVisible(chatTab);
      await tester.tap(chatTab);
      await tester.pumpAndSettle();
    });
  });
}
