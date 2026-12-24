import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/formatters.dart';
import '../../models/product.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/modern_navigation.dart';
import '../../widgets/common/receipt_dialog.dart';
import '../../widgets/common/status_banner.dart';
import '../chat/cashier_chat_list_screen.dart';
import 'cashier_history_sheet.dart';
import 'pos_dialogs.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();

  int _tabIndex = 0; // 0 = POS, 1 = Pesanan Masuk, 2 = Chat Pelanggan
  int _currentPage = 1;
  String _selectedCategory = 'semua';
  static const int _itemsPerPage = 12;
  TransactionProvider? _txProviderRef;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final auth = context.read<AuthProvider>();
    final storeId = auth.profile?.storeId;
    final uid = auth.profile?.id;
    if (storeId == null || uid == null) return;

    final txProvider = context.read<TransactionProvider>();
    _txProviderRef = txProvider;
    txProvider.watchStoreTransactions(storeId);

    await Future.wait([
      context.read<ProductProvider>().loadProducts(
            storeId,
            isOnline: auth.isOnline,
          ),
      txProvider.loadTransactions(storeId: storeId),
      context.read<AdminProvider>().loadDriversOnly(storeId),
      context.read<ChatProvider>().loadStoreConversations(
            storeId: storeId,
            currentUserId: uid,
          ),
    ]);
  }

  @override
  void dispose() {
    _txProviderRef?.stopWatchingStoreTransactions();
    _searchCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddProduct(ProductModel product) async {
    final txProvider = context.read<TransactionProvider>();
    if (product.isStockTracked && product.stock <= 0) return;

    if (product.unit == 'kg') {
      final qtyKg = await showWeightInputDialog(context, product);
      if (qtyKg == null || !mounted) return;
      final err = txProvider.addWeightedProductToCart(product, qtyKg);
      if (err != null) {
        _showWarning(err);
      } else {
        _searchCtrl.clear();
        setState(() {});
      }
      return;
    }

    if (product.isRental) {
      final rentalInfo = await showRentalInputDialog(context, product);
      if (rentalInfo == null || !mounted) return;
      txProvider.addRentalProductToCart(product, rentalInfo);
      _searchCtrl.clear();
      setState(() {});
      return;
    }

    final err = txProvider.addProductToCart(product);
    if (err != null) {
      _showWarning(err);
    } else {
      _searchCtrl.clear();
      setState(() {});
    }
  }

  void _showWarning(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.orange.shade700),
    );
  }

  Future<void> _handleCheckout() async {
    final auth = context.read<AuthProvider>();
    final txProvider = context.read<TransactionProvider>();
    final prodProvider = context.read<ProductProvider>();
    final drivers = context.read<AdminProvider>().drivers;
    final profile = auth.profile;
    final store = auth.store;

    if (profile?.storeId == null || txProvider.cart.isEmpty) return;

    final discount =
        double.tryParse(_discountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

    final input = await showCheckoutModal(
      context,
      subtotal: txProvider.cartSubtotal,
      manualDiscount: discount,
      drivers: drivers,
      isOnline: auth.isOnline,
    );
    if (input == null || !mounted) return;

    try {
      final saved = await txProvider.checkout(
        storeId: profile!.storeId!,
        cashierId: profile.id,
        cashierName: profile.fullName,
        customerName: input.customerName,
        manualDiscount: discount,
        deliveryFee: input.deliveryFee,
        paymentMethod: input.paymentMethod,
        paymentAmount: input.paymentAmount,
        orderType: input.orderType,
        driver: input.driver,
        deliveryAddress: input.deliveryAddress,
        deliveryPhone: input.deliveryPhone,
        qrisProofBytes: input.qrisProofBytes,
        note: input.note,
        isOnline: auth.isOnline,
      );

      _discountCtrl.clear();
      await auth.refreshPendingSyncCount();
      await prodProvider.loadProducts(profile.storeId!, isOnline: auth.isOnline);
      if (!mounted) return;

      if (input.orderType == 'delivery' &&
          input.driver != null &&
          input.driver!.phone.isNotEmpty) {
        final waPhone = Formatters.formatPhoneForWa(input.driver!.phone);
        final itemsText = saved.items
            .map((i) => '- ${Formatters.number(i.quantity)}x ${i.productName}')
            .join('\n');
        final msg =
            'Halo ${input.driver!.driverName}, ada pesanan baru!\n\n*No TRX:* ${saved.transactionNumber}\n*Pelanggan:* ${input.customerName}\n*Alamat:* ${input.deliveryAddress}\n*No HP:* ${input.deliveryPhone}\n\n*Pesanan:*\n$itemsText\n\n*Total Tagihan:* ${Formatters.currency(saved.total)}';
        final uri = Uri.parse(
          'https://wa.me/$waPhone?text=${Uri.encodeComponent(msg)}',
        );
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => ReceiptDialog(transaction: saved, store: store),
      );
    } catch (e) {
      if (!mounted) return;
      await showAppConfirmDialog(
        context,
        title: 'Transaksi Gagal',
        message: e.toString(),
        isAlert: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final prodProvider = context.watch<ProductProvider>();
    final txProvider = context.watch<TransactionProvider>();
    final chatProvider = context.watch<ChatProvider>();
    final store = auth.store;

    final enabledProducts = prodProvider.products.where((p) {
      if (p.category == 'barang' && !(store?.enableBarang ?? true)) return false;
      if (p.category == 'jasa' && !(store?.enableJasa ?? true)) return false;
      if (p.category == 'makanan' && !(store?.enableMakanan ?? true)) {
        return false;
      }
      if (_selectedCategory != 'semua' && p.category != _selectedCategory) {
        return false;
      }
      return true;
    }).toList();

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? enabledProducts
        : enabledProducts
            .where(
              (p) =>
                  p.productName.toLowerCase().contains(query) ||
                  (p.barcode?.toLowerCase().contains(query) ?? false),
            )
            .toList();

    final totalPages =
        filtered.isEmpty ? 1 : (filtered.length / _itemsPerPage).ceil();
    final safePage = _currentPage.clamp(1, totalPages);
    final startIdx = (safePage - 1) * _itemsPerPage;
    final pageProducts = query.isEmpty
        ? filtered.skip(startIdx).take(_itemsPerPage).toList()
        : filtered;

    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final navItems = [
      const SidebarNavItem(
        label: 'POS Kasir',
        icon: Icons.point_of_sale_outlined,
        activeIcon: Icons.point_of_sale,
        section: 'Operasional',
      ),
      SidebarNavItem(
        label: 'Pesanan Masuk',
        icon: Icons.notifications_active_outlined,
        activeIcon: Icons.notifications_active,
        section: 'Operasional',
        badgeCount: txProvider.incomingCustomerOrders.length,
      ),
      SidebarNavItem(
        label: 'Chat Pelanggan',
        icon: Icons.chat_bubble_outline,
        activeIcon: Icons.chat_bubble,
        section: 'Komunikasi',
        badgeCount: chatProvider.totalUnreadCount,
      ),
    ];

    Future<void> handleLogout() async {
      final ok = await showAppConfirmDialog(
        context,
        title: 'Keluar Aplikasi',
        message: 'Anda yakin ingin logout?',
        confirmLabel: 'Logout',
      );
      if (!ok || !mounted) return;
      await chatProvider.disposeAll();
      await auth.signOut();
    }

    Widget buildSidebar({bool closeDrawer = false}) {
      return ModernSidebar(
        title: store?.storeName ?? 'NexaPos',
        subtitle: auth.profile?.fullName ?? '',
        roleLabel: auth.profile?.role ?? 'kasir',
        items: navItems,
        selectedIndex: _tabIndex,
        onSelect: (idx) {
          setState(() => _tabIndex = idx);
          if (closeDrawer && mounted) Navigator.of(context).pop();
        },
        footerAction: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
          ),
          onPressed: () {
            if (closeDrawer) Navigator.of(context).pop();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => CashierHistorySheet(store: store),
            );
          },
          icon: const Icon(Icons.history_rounded, size: 18),
          label: const Text('Riwayat Transaksi'),
        ),
        onLogout: handleLogout,
      );
    }

    return Scaffold(
      drawer: isWide ? null : Drawer(child: buildSidebar(closeDrawer: true)),
      body: Row(
        children: [
          if (isWide) buildSidebar(),
          Expanded(
            child: Column(
              children: [
                AppBar(
                  automaticallyImplyLeading: !isWide,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        navItems[_tabIndex].label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        '${store?.storeName ?? 'NexaPos'} • Kasir: ${auth.profile?.fullName ?? ''}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Riwayat Transaksi',
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => CashierHistorySheet(store: store),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded),
                    ),
                    IconButton(
                      tooltip: 'Refresh Data',
                      onPressed: _initData,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    if (!isWide)
                      IconButton(
                        tooltip: 'Keluar',
                        onPressed: handleLogout,
                        icon:
                            const Icon(Icons.logout_rounded, color: Colors.red),
                      ),
                  ],
                ),
                const StatusBanner(),
                ModernNavTabsBar(
                  items: navItems,
                  selectedIndex: _tabIndex,
                  onSelect: (idx) => setState(() => _tabIndex = idx),
                ),
                Expanded(
                  child: SmoothTabSwitcher(
                    tabKey: _tabIndex,
                    child: switch (_tabIndex) {
                      1 => _buildIncomingOrdersTab(
                          auth,
                          txProvider,
                          prodProvider,
                          store,
                        ),
                      2 => const CashierChatListScreen(),
                      _ => LayoutBuilder(
                          builder: (context, constraints) {
                            final isSplit = constraints.maxWidth >= 780;
                            if (isSplit) {
                              return Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildProductsArea(
                                      pageProducts,
                                      totalPages,
                                      safePage,
                                      query.isEmpty,
                                      prodProvider.isLoading,
                                    ),
                                  ),
                                  const VerticalDivider(width: 1),
                                  SizedBox(
                                    width: 375,
                                    child: _buildCartPanel(txProvider),
                                  ),
                                ],
                              );
                            }
                            return _buildProductsArea(
                              pageProducts,
                              totalPages,
                              safePage,
                              query.isEmpty,
                              prodProvider.isLoading,
                            );
                          },
                        ),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 0 &&
              MediaQuery.sizeOf(context).width < 780
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.85,
                  child: _buildCartPanel(txProvider, isBottomSheet: true),
                ),
              ),
              icon: const Icon(Icons.shopping_cart_rounded),
              label: Text(
                'Keranjang (${txProvider.cartItemCount}) • ${Formatters.currency(txProvider.cartSubtotal)}',
              ),
            )
          : null,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.point_of_sale_outlined),
                  selectedIcon: Icon(Icons.point_of_sale),
                  label: 'POS Kasir',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible:
                        txProvider.incomingCustomerOrders.isNotEmpty,
                    label: Text('${txProvider.incomingCustomerOrders.length}'),
                    child: const Icon(Icons.notifications_active_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible:
                        txProvider.incomingCustomerOrders.isNotEmpty,
                    label: Text('${txProvider.incomingCustomerOrders.length}'),
                    child: const Icon(Icons.notifications_active),
                  ),
                  label: 'Pesanan',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: chatProvider.totalUnreadCount > 0,
                    label: Text('${chatProvider.totalUnreadCount}'),
                    child: const Icon(Icons.chat_bubble_outline),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: chatProvider.totalUnreadCount > 0,
                    label: Text('${chatProvider.totalUnreadCount}'),
                    child: const Icon(Icons.chat_bubble),
                  ),
                  label: 'Chat',
                ),
              ],
            ),
    );
  }

  Widget _buildIncomingOrdersTab(
    AuthProvider auth,
    TransactionProvider txProvider,
    ProductProvider prodProvider,
    dynamic store,
  ) {
    final orders = txProvider.incomingCustomerOrders;
    final drivers = context.watch<AdminProvider>().drivers;
    final storeId = auth.profile?.storeId ?? '';
    final cashierId = auth.profile?.id ?? '';
    final cashierName = auth.profile?.fullName ?? 'Kasir';

    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 60,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 10),
            const Text(
              'Belum ada pesanan masuk dari pelanggan.',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => txProvider.loadTransactions(storeId: storeId),
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final tx = orders[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'PESANAN BARU',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tx.transactionNumber,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        Formatters.timeOnly(tx.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pelanggan: ${tx.customerName ?? '-'} • ${tx.orderType == 'delivery' ? 'Pesan Antar' : 'Ambil di Toko'} • ${tx.paymentMethod.toUpperCase()}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (tx.orderType == 'delivery')
                    Text(
                      'Alamat: ${tx.deliveryAddress ?? '-'} (${tx.deliveryPhone ?? '-'})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  if ((tx.transactionNote ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Catatan: ${tx.transactionNote}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.deepOrange,
                        ),
                      ),
                    ),
                  const Divider(height: 18),
                  ...tx.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${Formatters.number(item.quantity)} ${item.unit} x ${item.productName}',
                          ),
                          Text(
                            Formatters.currency(item.subtotal),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Tagihan',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        Formatters.currency(tx.total),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: () async {
                          final ok = await showAppConfirmDialog(
                            context,
                            title: 'Terima & Selesaikan Pesanan',
                            message:
                                'Konfirmasi pesanan ${tx.transactionNumber} sebagai diterima & lunas?',
                            confirmColor: const Color(0xFF059669),
                            icon: Icons.check_circle_outline,
                          );
                          if (!ok || !mounted) return;
                          await txProvider.acceptCustomerOrder(
                            transactionId: tx.id,
                            cashierId: cashierId,
                            cashierName: cashierName,
                            totalAmount: tx.total,
                          );
                          await txProvider.loadTransactions(storeId: storeId);
                          if (!mounted) return;
                          final updated = txProvider.transactions
                              .where((e) => e.id == tx.id)
                              .firstOrNull;
                          if (updated != null) {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => ReceiptDialog(
                                transaction: updated,
                                store: store,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('Terima & Lunas'),
                      ),
                      if (tx.orderType == 'delivery' && drivers.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDialog<dynamic>(
                              context: context,
                              builder: (ctx) => SimpleDialog(
                                title: const Text('Pilih Driver'),
                                children: drivers
                                    .map(
                                      (d) => SimpleDialogOption(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(d),
                                        child: Text(
                                            '${d.driverName} (${d.phone})'),
                                      ),
                                    )
                                    .toList(),
                              ),
                            );
                            if (picked != null && mounted) {
                              await txProvider.changeDriver(tx.id, picked);
                              await txProvider.loadTransactions(
                                  storeId: storeId);
                            }
                          },
                          icon: const Icon(Icons.local_shipping, size: 16),
                          label: Text(tx.driverName ?? 'Tugaskan Driver'),
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: Colors.red),
                        onPressed: () async {
                          final ok = await showAppConfirmDialog(
                            context,
                            title: 'Batalkan Pesanan',
                            message:
                                'Batalkan pesanan ${tx.transactionNumber}? Stok produk akan dikembalikan.',
                          );
                          if (!ok || !mounted) return;
                          await txProvider.cancelTransaction(tx.id);
                          await prodProvider.loadProducts(storeId);
                          await txProvider.loadTransactions(storeId: storeId);
                        },
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Tolak / Batal'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductsArea(
    List<ProductModel> products,
    int totalPages,
    int currentPage,
    bool showPagination,
    bool isLoading,
  ) {
    final store = context.watch<AuthProvider>().store;
    final categoryChips = <(String, String)>[
      ('semua', 'Semua'),
      if (store?.enableBarang ?? true) ('barang', 'Barang'),
      if (store?.enableMakanan ?? true) ('makanan', 'Makanan'),
      if (store?.enableJasa ?? true) ('jasa', 'Jasa / Sewa'),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Cari nama produk atau barcode...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  fillColor: Colors.white,
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _currentPage = 1);
                          },
                        )
                      : null,
                ),
                onChanged: (_) => setState(() => _currentPage = 1),
                onSubmitted: (_) {
                  if (products.length == 1) {
                    _handleAddProduct(products.first);
                  }
                },
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final cat in categoryChips)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.$2),
                          selected: _selectedCategory == cat.$1,
                          onSelected: (_) => setState(() {
                            _selectedCategory = cat.$1;
                            _currentPage = 1;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: isLoading && products.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : products.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 56,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Tidak ada produk yang cocok.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 84),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 205,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.78,
                      ),
                      itemCount: products.length,
                      itemBuilder: (ctx, i) {
                        final p = products[i];
                        final outOfStock = p.isOutOfStock;
                        final lossPrice = p.purchasePrice > 0 &&
                            p.sellingPrice < p.purchasePrice;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: outOfStock
                                ? null
                                : () => _handleAddProduct(p),
                            child: Opacity(
                              opacity: outOfStock ? 0.5 : 1,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        children: [
                                          Container(
                                            width: double.infinity,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: p.imageUrl != null &&
                                                    p.imageUrl!.isNotEmpty
                                                ? Image.network(
                                                    p.imageUrl!,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, _, _) =>
                                                        const Center(
                                                      child: Icon(
                                                        Icons
                                                            .inventory_2_outlined,
                                                        size: 32,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                  )
                                                : const Center(
                                                    child: Icon(
                                                      Icons
                                                          .inventory_2_outlined,
                                                      size: 32,
                                                      color: Color(0xFF94A3B8),
                                                    ),
                                                  ),
                                          ),
                                          if (p.hasActiveDiscount)
                                            Positioned(
                                              top: 6,
                                              right: 6,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange.shade600,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '-${p.discountPercentage.toStringAsFixed(0)}%',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      p.productName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: outOfStock
                                            ? Colors.red.shade50
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        p.category == 'jasa'
                                            ? (p.isRental ? 'Rental' : 'Jasa')
                                            : (outOfStock
                                                ? 'Stok Habis'
                                                : 'Stok: ${Formatters.number(p.stock)} ${p.unit}'),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: outOfStock
                                              ? Colors.red.shade700
                                              : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${Formatters.currency(p.effectivePrice)}/${p.unit}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: lossPrice
                                            ? Colors.red
                                            : const Color(0xFF059669),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
        if (showPagination && totalPages > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: currentPage > 1
                      ? () => setState(() => _currentPage = currentPage - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('Hal $currentPage / $totalPages'),
                IconButton(
                  onPressed: currentPage < totalPages
                      ? () => setState(() => _currentPage = currentPage + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCartPanel(
    TransactionProvider txProvider, {
    bool isBottomSheet = false,
  }) {
    final discount =
        double.tryParse(_discountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final total =
        (txProvider.cartSubtotal - discount).clamp(0, double.infinity).toDouble();

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.shopping_cart_outlined, color: Colors.white),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Keranjang Belanja',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (txProvider.cart.isNotEmpty)
                  TextButton(
                    onPressed: txProvider.clearCart,
                    child: const Text(
                      'Kosongkan',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                if (isBottomSheet)
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
              ],
            ),
          ),
          Expanded(
            child: txProvider.cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.remove_shopping_cart_outlined,
                          size: 48,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Keranjang masih kosong',
                          style: TextStyle(color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: txProvider.cart.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final line = txProvider.cart[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.product.productName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${Formatters.currency(line.finalPrice)} / ${line.product.unit}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2563EB),
                                    ),
                                  ),
                                  if (line.rentalInfo != null)
                                    Text(
                                      'Peminjam: ${line.rentalInfo!.borrowerName}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.orange,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline,
                                      size: 20),
                                  onPressed: () =>
                                      txProvider.updateCartQuantity(i, -1),
                                ),
                                Text(
                                  Formatters.number(line.quantity),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline,
                                      size: 20),
                                  onPressed: () =>
                                      txProvider.updateCartQuantity(i, 1),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      txProvider.removeCartItem(i),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                    Text(
                      Formatters.currency(txProvider.cartSubtotal),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _discountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Diskon Manual (Rp)',
                    isDense: true,
                    fillColor: Colors.white,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Akhir',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                          Text(
                            Formatters.currency(total),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                      if (total > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${Formatters.terbilang(total)} Rupiah',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF3B82F6),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: txProvider.cart.isEmpty
                      ? null
                      : () {
                          if (isBottomSheet) Navigator.of(context).pop();
                          _handleCheckout();
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                  ),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Proses Pembayaran'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
