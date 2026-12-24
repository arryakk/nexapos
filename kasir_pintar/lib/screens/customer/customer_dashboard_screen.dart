import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../models/product.dart';
import '../../models/store.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../services/product_service.dart';
import '../../services/profile_service.dart';
import '../../services/transaction_service.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/modern_navigation.dart';
import '../../widgets/common/receipt_dialog.dart';
import '../chat/chat_room_screen.dart';
import '../chat/customer_chat_list_screen.dart';
import 'customer_profile_tab.dart';

class _CustomerCartItem {
  final ProductModel product;
  double quantity;

  _CustomerCartItem({required this.product, required this.quantity});

  double get subtotal => product.effectivePrice * quantity;
}

class CustomerDashboardScreen extends StatefulWidget {
  const CustomerDashboardScreen({super.key});

  @override
  State<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen> {
  final ProfileService _profileService = ProfileService();
  final ProductService _productService = ProductService();
  final TextEditingController _searchCtrl = TextEditingController();

  int _tabIndex = 0; // 0 = Katalog, 1 = Pesanan Saya, 2 = Chat Kasir
  String _selectedCategory = 'semua';
  List<StoreModel> _stores = [];
  StoreModel? _selectedStore;
  List<ProductModel> _products = [];
  final List<_CustomerCartItem> _cart = [];
  bool _loadingStores = true;
  bool _loadingProducts = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final uid = context.read<AuthProvider>().profile?.id;
    setState(() => _loadingStores = true);
    try {
      _stores = await _profileService.listAvailableStores();
      if (_stores.isNotEmpty) {
        _selectedStore ??= _stores.first;
        await _loadStoreProducts(_selectedStore!.id);
      }
      if (uid != null && mounted) {
        await Future.wait([
          context.read<ChatProvider>().loadCustomerConversations(uid),
          context.read<TransactionProvider>().loadCustomerOrders(uid),
        ]);
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _loadingStores = false);
    }
  }

  Future<void> _loadStoreProducts(String storeId) async {
    setState(() => _loadingProducts = true);
    try {
      _products = await _productService.fetchStoreCatalogForCustomer(storeId);
    } catch (_) {
      _products = [];
    } finally {
      if (mounted) setState(() => _loadingProducts = false);
    }
  }

  Future<void> _chatSelectedStore() async {
    final store = _selectedStore;
    final uid = context.read<AuthProvider>().profile?.id;
    if (store == null || uid == null) return;

    final conv = await context
        .read<ChatProvider>()
        .startOrResumeCustomerConversation(storeId: store.id, customerId: uid);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          conversation: conv,
          isCashierView: false,
        ),
      ),
    );
  }

  void _addToCart(ProductModel product, double qty) {
    final idx = _cart.indexWhere((e) => e.product.id == product.id);
    setState(() {
      if (idx != -1) {
        final next = _cart[idx].quantity + qty;
        _cart[idx].quantity = product.isStockTracked
            ? next.clamp(0, product.stock).toDouble()
            : next;
      } else {
        _cart.add(_CustomerCartItem(product: product, quantity: qty));
      }
    });
  }

  Future<void> _onProductTap(ProductModel product) async {
    if (product.isOutOfStock) return;
    double qty = product.unit == 'kg' ? 0.5 : 1.0;
    final qtyCtrl = TextEditingController(text: Formatters.number(qty));

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final parsed =
              double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? qty;
          final validQty = parsed > 0 &&
              (!product.isStockTracked || parsed <= product.stock);
          final estTotal = parsed * product.effectivePrice;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: product.imageUrl != null &&
                              product.imageUrl!.isNotEmpty
                          ? Image.network(
                              product.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.inventory_2_outlined,
                                size: 30,
                              ),
                            )
                          : const Icon(Icons.inventory_2_outlined, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.productName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${Formatters.currency(product.effectivePrice)} / ${product.unit}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF059669),
                            ),
                          ),
                          if (product.isStockTracked)
                            Text(
                              'Stok tersedia: ${Formatters.number(product.stock)} ${product.unit}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text(
                      'Jumlah Beli:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    IconButton.outlined(
                      onPressed: () {
                        final step = product.unit == 'kg' ? 0.5 : 1.0;
                        final next = (parsed - step)
                            .clamp(product.unit == 'kg' ? 0.1 : 1.0, 999999.0);
                        setModalState(() {
                          qty = next;
                          qtyCtrl.text = Formatters.number(next);
                        });
                      },
                      icon: const Icon(Icons.remove),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 84,
                      child: TextField(
                        controller: qtyCtrl,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          suffixText: product.unit,
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      onPressed: () {
                        final step = product.unit == 'kg' ? 0.5 : 1.0;
                        var next = parsed + step;
                        if (product.isStockTracked && next > product.stock) {
                          next = product.stock;
                        }
                        setModalState(() {
                          qty = next;
                          qtyCtrl.text = Formatters.number(next);
                        });
                      },
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Subtotal'),
                      Text(
                        Formatters.currency(estTotal > 0 ? estTotal : 0),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!validQty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Jumlah tidak valid atau melebihi stok (${Formatters.number(product.stock)}).',
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: validQty
                            ? () => Navigator.of(ctx).pop('cart')
                            : null,
                        icon: const Icon(Icons.add_shopping_cart),
                        label: const Text('Keranjang'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: validQty
                            ? () => Navigator.of(ctx).pop('buy_now')
                            : null,
                        icon: const Icon(Icons.send_rounded),
                        label: const Text('Beli & Kirim ke Kasir'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    final finalQty =
        double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? qty;
    qtyCtrl.dispose();

    if (action == null || !mounted || finalQty <= 0) return;

    if (action == 'cart') {
      _addToCart(product, finalQty);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.productName} ditambahkan ke keranjang.'),
        ),
      );
    } else if (action == 'buy_now') {
      await _openOrderSubmitSheet(
        singleItem: _CustomerCartItem(product: product, quantity: finalQty),
      );
    }
  }

  Future<void> _openOrderSubmitSheet({_CustomerCartItem? singleItem}) async {
    final store = _selectedStore;
    final profile = context.read<AuthProvider>().profile;
    if (store == null || profile == null) return;

    final itemsToOrder =
        singleItem != null ? [singleItem] : List<_CustomerCartItem>.from(_cart);
    if (itemsToOrder.isEmpty) return;

    final submitted = await showModalBottomSheet<CustomerOrderResult>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _CustomerOrderSubmitSheet(
        store: store,
        initialName: profile.fullName,
        initialPhone: profile.phone,
        itemsToOrder: itemsToOrder,
        canRemoveItems: singleItem == null,
        onRemoveItem: (productId) {
          if (!mounted) return;
          setState(() {
            _cart.removeWhere((c) => c.product.id == productId);
          });
        },
      ),
    );

    if (submitted != null && mounted) {
      if (singleItem == null) {
        setState(() => _cart.clear());
      }
      await Future.wait([
        _loadStoreProducts(store.id),
        context.read<TransactionProvider>().loadCustomerOrders(profile.id),
        context.read<ChatProvider>().loadCustomerConversations(profile.id),
      ]);
      if (!mounted) return;
      await showAppConfirmDialog(
        context,
        title: 'Pesanan Terkirim ke Kasir!',
        message:
            'No. Pesanan: ${submitted.transactionNumber}\nTotal: ${Formatters.currency(submitted.total)}\n\nPesanan dan rincian barang sudah dikirim langsung ke Kasir & ruang Chat toko.',
        confirmColor: const Color(0xFF059669),
        icon: Icons.check_circle_outline,
        isAlert: true,
      );
      if (mounted) {
        setState(() => _tabIndex = 1);
      }
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final chatProvider = context.read<ChatProvider>();
    final ok = await showAppConfirmDialog(
      context,
      title: 'Logout',
      message: 'Anda yakin ingin keluar?',
      confirmLabel: 'Logout',
    );
    if (!ok || !mounted) return;
    await chatProvider.disposeAll();
    await auth.signOut();
  }

  void _selectTab(int idx) {
    setState(() => _tabIndex = idx);
    final uid = context.read<AuthProvider>().profile?.id;
    if (idx == 1 && uid != null) {
      context.read<TransactionProvider>().loadCustomerOrders(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final unread = context.watch<ChatProvider>().totalUnreadCount;
    final txProvider = context.watch<TransactionProvider>();
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    final pendingOrdersCount = txProvider.customerOrders
        .where((o) => o.transactionStatus == 'pending')
        .length;

    final navItems = [
      const SidebarNavItem(
        label: 'Katalog Toko',
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront,
        section: 'Belanja',
      ),
      SidebarNavItem(
        label: 'Pesanan Saya',
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        section: 'Belanja',
        badgeCount: pendingOrdersCount,
      ),
      SidebarNavItem(
        label: 'Chat Kasir',
        icon: Icons.chat_bubble_outline,
        activeIcon: Icons.chat_bubble,
        section: 'Bantuan',
        badgeCount: unread,
      ),
      const SidebarNavItem(
        label: 'Profil Saya',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        section: 'Akun',
      ),
    ];

    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredProducts = _products.where((p) {
      if (_selectedCategory != 'semua' && p.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        return p.productName.toLowerCase().contains(query) ||
            (p.barcode?.toLowerCase().contains(query) ?? false);
      }
      return true;
    }).toList();

    final cartTotal = _cart.fold<double>(0, (sum, i) => sum + i.subtotal);

    Widget buildSidebar({bool closeDrawerOnTap = false}) {
      return ModernSidebar(
        title: 'NexaPos',
        subtitle: auth.profile?.fullName ?? '',
        roleLabel: 'Pelanggan',
        items: navItems,
        selectedIndex: _tabIndex,
        onSelect: (idx) {
          _selectTab(idx);
          if (closeDrawerOnTap && mounted) {
            Navigator.of(context).pop();
          }
        },
        footerAction: _selectedStore != null
            ? FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                ),
                onPressed: () {
                  if (closeDrawerOnTap) Navigator.of(context).pop();
                  _chatSelectedStore();
                },
                icon: const Icon(Icons.chat_outlined, size: 18),
                label: const Text('Chat Toko Aktif'),
              )
            : null,
        onLogout: _logout,
      );
    }

    return Scaffold(
      drawer: isWide ? null : Drawer(child: buildSidebar(closeDrawerOnTap: true)),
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
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'Pelanggan: ${auth.profile?.fullName ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Edit Profil',
                      onPressed: () => _selectTab(3),
                      icon: (auth.profile?.avatarUrl ?? '').isNotEmpty
                          ? CircleAvatar(
                              radius: 13,
                              backgroundImage:
                                  NetworkImage(auth.profile!.avatarUrl!),
                            )
                          : const Icon(Icons.account_circle_outlined),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _init,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    if (!isWide)
                      IconButton(
                        tooltip: 'Logout',
                        onPressed: _logout,
                        icon: const Icon(Icons.logout_rounded, color: Colors.red),
                      ),
                  ],
                ),
                ModernNavTabsBar(
                  items: navItems,
                  selectedIndex: _tabIndex,
                  onSelect: _selectTab,
                ),
                Expanded(
                  child: SmoothTabSwitcher(
                    tabKey: _tabIndex,
                    child: switch (_tabIndex) {
                    1 => _buildMyOrdersTab(txProvider, auth),
                    2 => const CustomerChatListScreen(),
                    3 => CustomerProfileTab(onLogout: _logout),
                    _ => _loadingStores
                        ? const Center(child: CircularProgressIndicator())
                        : _stores.isEmpty
                            ? const Center(
                                child: Text('Belum ada toko yang tersedia.'),
                              )
                            : Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        14, 12, 14, 6),
                                    child: Column(
                                      children: [
                                        if (_selectedStore != null)
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                                milliseconds: 260),
                                            switchInCurve: Curves.easeOutCubic,
                                            child: Container(
                                              key: ValueKey(
                                                  _selectedStore!.id),
                                              padding: const EdgeInsets.all(14),
                                              margin: const EdgeInsets.only(
                                                  bottom: 12),
                                              decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0xFF1E3A8A),
                                                  Color(0xFF2563EB),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF2563EB)
                                                      .withValues(alpha: 0.22),
                                                  blurRadius: 14,
                                                  offset: const Offset(0, 6),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.all(10),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.16),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  child: const Icon(
                                                    Icons.storefront_rounded,
                                                    color: Colors.white,
                                                    size: 24,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        _selectedStore!
                                                            .storeName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 16,
                                                        ),
                                                      ),
                                                      if (_selectedStore!
                                                          .storeAddress
                                                          .isNotEmpty)
                                                        Text(
                                                          _selectedStore!
                                                              .storeAddress,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            color:
                                                                Colors.white70,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                FilledButton.icon(
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor:
                                                        Colors.white,
                                                    foregroundColor:
                                                        const Color(0xFF1E3A8A),
                                                  ),
                                                  onPressed: _chatSelectedStore,
                                                  icon: const Icon(
                                                    Icons.chat_outlined,
                                                    size: 16,
                                                  ),
                                                  label: const Text('Chat'),
                                                ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        LayoutBuilder(
                                          builder: (context, constraints) {
                                            final storeDropdown =
                                                DropdownButtonFormField<
                                                    StoreModel>(
                                              initialValue: _selectedStore,
                                              isExpanded: true,
                                              decoration: const InputDecoration(
                                                labelText: 'Ganti Toko',
                                                fillColor: Colors.white,
                                              ),
                                              items: _stores
                                                  .map(
                                                    (s) => DropdownMenuItem(
                                                      value: s,
                                                      child: Text(
                                                        s.storeName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                              onChanged: (s) {
                                                if (s == null) return;
                                                setState(() {
                                                  _selectedStore = s;
                                                  _cart.clear();
                                                });
                                                _loadStoreProducts(s.id);
                                              },
                                            );

                                            final searchField = TextField(
                                              controller: _searchCtrl,
                                              decoration: InputDecoration(
                                                hintText:
                                                    'Cari barang yang ingin dibeli...',
                                                prefixIcon: const Icon(
                                                    Icons.search_rounded),
                                                fillColor: Colors.white,
                                                suffixIcon: _searchCtrl
                                                        .text.isNotEmpty
                                                    ? IconButton(
                                                        icon: const Icon(
                                                            Icons.clear),
                                                        onPressed: () {
                                                          _searchCtrl.clear();
                                                          setState(() {});
                                                        },
                                                      )
                                                    : null,
                                              ),
                                              onChanged: (_) => setState(() {}),
                                            );

                                            if (constraints.maxWidth < 560) {
                                              return Column(
                                                children: [
                                                  storeDropdown,
                                                  const SizedBox(height: 10),
                                                  searchField,
                                                ],
                                              );
                                            }
                                            return Row(
                                              children: [
                                                Expanded(
                                                  flex: 2,
                                                  child: storeDropdown,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  flex: 3,
                                                  child: searchField,
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                        const SizedBox(height: 10),
                                        SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: [
                                              for (final cat in <(String, String)>[
                                                ('semua', 'Semua'),
                                                if (_selectedStore?.enableBarang ?? true)
                                                  ('barang', 'Barang'),
                                                if (_selectedStore?.enableMakanan ?? true)
                                                  ('makanan', 'Makanan'),
                                                if (_selectedStore?.enableJasa ?? true)
                                                  ('jasa', 'Jasa'),
                                              ])
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 8),
                                                  child: ChoiceChip(
                                                    label: Text(cat.$2),
                                                    selected:
                                                        _selectedCategory ==
                                                            cat.$1,
                                                    onSelected: (_) => setState(
                                                      () => _selectedCategory =
                                                          cat.$1,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: _loadingProducts
                                        ? const Center(
                                            child: CircularProgressIndicator())
                                        : filteredProducts.isEmpty
                                            ? const Center(
                                                child: Text(
                                                  'Produk tidak ditemukan.',
                                                  style: TextStyle(
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              )
                                            : GridView.builder(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        14, 6, 14, 88),
                                                gridDelegate:
                                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                                  maxCrossAxisExtent: 215,
                                                  mainAxisSpacing: 12,
                                                  crossAxisSpacing: 12,
                                                  childAspectRatio: 0.77,
                                                ),
                                                itemCount:
                                                    filteredProducts.length,
                                                itemBuilder: (_, i) {
                                                  final p = filteredProducts[i];
                                                  final outOfStock =
                                                      p.isOutOfStock;
                                                  return Card(
                                                    clipBehavior:
                                                        Clip.antiAlias,
                                                    child: InkWell(
                                                      onTap: outOfStock
                                                          ? null
                                                          : () =>
                                                              _onProductTap(p),
                                                      child: Opacity(
                                                        opacity: outOfStock
                                                            ? 0.5
                                                            : 1,
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(10),
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Expanded(
                                                                child: Stack(
                                                                  children: [
                                                                    Container(
                                                                      width: double
                                                                          .infinity,
                                                                      decoration:
                                                                          BoxDecoration(
                                                                        color: const Color(
                                                                            0xFFF1F5F9),
                                                                        borderRadius:
                                                                            BorderRadius.circular(12),
                                                                      ),
                                                                      clipBehavior:
                                                                          Clip.antiAlias,
                                                                      child: p.imageUrl != null &&
                                                                              p.imageUrl!.isNotEmpty
                                                                          ? Image.network(
                                                                              p.imageUrl!,
                                                                              fit: BoxFit.cover,
                                                                              errorBuilder: (_, _, _) => const Center(
                                                                                child: Icon(Icons.inventory_2_outlined),
                                                                              ),
                                                                            )
                                                                          : const Center(
                                                                              child: Icon(
                                                                                Icons.inventory_2_outlined,
                                                                                size: 32,
                                                                                color: Color(0xFF94A3B8),
                                                                              ),
                                                                            ),
                                                                    ),
                                                                    if (p
                                                                        .hasActiveDiscount)
                                                                      Positioned(
                                                                        top: 6,
                                                                        right:
                                                                            6,
                                                                        child:
                                                                            Container(
                                                                          padding:
                                                                              const EdgeInsets.symmetric(
                                                                            horizontal:
                                                                                6,
                                                                            vertical:
                                                                                2,
                                                                          ),
                                                                          decoration:
                                                                              BoxDecoration(
                                                                            color:
                                                                                Colors.orange.shade600,
                                                                            borderRadius:
                                                                                BorderRadius.circular(8),
                                                                          ),
                                                                          child:
                                                                              Text(
                                                                            '-${p.discountPercentage.toStringAsFixed(0)}%',
                                                                            style: const TextStyle(
                                                                                color: Colors.white,
                                                                                fontSize: 10,
                                                                                fontWeight: FontWeight.bold),
                                                                          ),
                                                                        ),
                                                                      ),
                                                                  ],
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 8),
                                                              Text(
                                                                p.productName,
                                                                maxLines: 2,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  fontSize:
                                                                      13.5,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 4),
                                                              Text(
                                                                '${Formatters.currency(p.effectivePrice)}/${p.unit}',
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: Color(
                                                                      0xFF059669),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 4),
                                                              Row(
                                                                mainAxisAlignment:
                                                                    MainAxisAlignment
                                                                        .spaceBetween,
                                                                children: [
                                                                  Text(
                                                                    p.category ==
                                                                            'jasa'
                                                                        ? 'Layanan Jasa'
                                                                        : (outOfStock
                                                                            ? 'Habis'
                                                                            : 'Stok: ${Formatters.number(p.stock)}'),
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          11,
                                                                      color: outOfStock
                                                                          ? Colors
                                                                              .red
                                                                          : const Color(
                                                                              0xFF64748B),
                                                                    ),
                                                                  ),
                                                                  if (!outOfStock)
                                                                    Container(
                                                                      padding: const EdgeInsets
                                                                          .all(
                                                                          4),
                                                                      decoration:
                                                                          BoxDecoration(
                                                                        color: const Color(
                                                                            0xFFDBEAFE),
                                                                        borderRadius:
                                                                            BorderRadius.circular(8),
                                                                      ),
                                                                      child:
                                                                          const Icon(
                                                                        Icons
                                                                            .add_shopping_cart,
                                                                        size:
                                                                            15,
                                                                        color: Color(
                                                                            0xFF2563EB),
                                                                      ),
                                                                    ),
                                                                ],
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
                                ],
                              ),
                  },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tabIndex == 0 && _cart.isNotEmpty
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              onPressed: () => _openOrderSubmitSheet(),
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                'Kirim ke Kasir (${_cart.length}) • ${Formatters.currency(cartTotal)}',
              ),
            )
          : null,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: _selectTab,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.storefront_outlined),
                  selectedIcon: Icon(Icons.storefront),
                  label: 'Katalog',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pendingOrdersCount > 0,
                    label: Text('$pendingOrdersCount'),
                    child: const Icon(Icons.receipt_long_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingOrdersCount > 0,
                    label: Text('$pendingOrdersCount'),
                    child: const Icon(Icons.receipt_long),
                  ),
                  label: 'Pesanan',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.chat_bubble_outline),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.chat_bubble),
                  ),
                  label: 'Chat Kasir',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            ),
    );
  }

  Widget _buildMyOrdersTab(
    TransactionProvider txProvider,
    AuthProvider auth,
  ) {
    final uid = auth.profile?.id ?? '';
    return RefreshIndicator(
      onRefresh: () => txProvider.loadCustomerOrders(uid),
      child: txProvider.isLoading && txProvider.customerOrders.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : txProvider.customerOrders.isEmpty
              ? const Center(
                  child: Text(
                    'Belum ada pesanan. Klik produk di Katalog untuk memesan.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: txProvider.customerOrders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final tx = txProvider.customerOrders[i];
                    final (bg, fg, label) = switch (tx.transactionStatus) {
                      'completed' => (
                          Colors.green.shade100,
                          Colors.green.shade800,
                          'Diproses / Lunas'
                        ),
                      'pending' => (
                          Colors.amber.shade100,
                          Colors.amber.shade900,
                          'Menunggu Kasir'
                        ),
                      _ => (
                          Colors.red.shade100,
                          Colors.red.shade800,
                          'Dibatalkan'
                        ),
                    };

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tx.transactionNumber,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${Formatters.dateTime(tx.createdAt)} • ${tx.orderType == 'delivery' ? 'Pesan Antar' : 'Ambil di Toko'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const Divider(height: 18),
                            ...tx.items.map(
                              (item) => Text(
                                '• ${Formatters.number(item.quantity)} ${item.unit} ${item.productName} (${Formatters.currency(item.subtotal)})',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total: ${Formatters.currency(tx.total)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (_) => ReceiptDialog(
                                      transaction: tx,
                                      store: _selectedStore,
                                    ),
                                  ),
                                  icon:
                                      const Icon(Icons.receipt_long, size: 16),
                                  label: const Text('Nota'),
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
}

class _CustomerOrderSubmitSheet extends StatefulWidget {
  final StoreModel store;
  final String initialName;
  final String initialPhone;
  final List<_CustomerCartItem> itemsToOrder;
  final bool canRemoveItems;
  final void Function(String productId) onRemoveItem;

  const _CustomerOrderSubmitSheet({
    required this.store,
    required this.initialName,
    required this.initialPhone,
    required this.itemsToOrder,
    required this.canRemoveItems,
    required this.onRemoveItem,
  });

  @override
  State<_CustomerOrderSubmitSheet> createState() =>
      _CustomerOrderSubmitSheetState();
}

class _CustomerOrderSubmitSheetState extends State<_CustomerOrderSubmitSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _noteCtrl;

  String _orderType = 'dine-in';
  String _paymentMethod = 'cash';
  bool _isSubmitting = false;
  bool _isGettingGps = false;
  double? _gpsLat;
  double? _gpsLng;
  String? _gpsAddressName;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
    _addressCtrl = TextEditingController();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchGpsLocation() async {
    setState(() => _isGettingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aktifkan layanan lokasi (GPS) di perangkat Anda.'),
          ),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Izin lokasi ditolak. Aktifkan izin lokasi di Pengaturan.'),
          ),
        );
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      String? readableAddress;
      try {
        final placemarks = await Geocoding().placemarkFromCoordinates(
          pos.latitude,
          pos.longitude,
        );
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final parts = <String>[
            if ((p.street ?? '').trim().isNotEmpty) p.street!.trim(),
            if ((p.subLocality ?? '').trim().isNotEmpty) p.subLocality!.trim(),
            if ((p.locality ?? '').trim().isNotEmpty) p.locality!.trim(),
            if ((p.subAdministrativeArea ?? '').trim().isNotEmpty)
              p.subAdministrativeArea!.trim(),
            if ((p.administrativeArea ?? '').trim().isNotEmpty)
              p.administrativeArea!.trim(),
          ];
          final unique = <String>[];
          for (final part in parts) {
            if (!unique.contains(part)) unique.add(part);
          }
          if (unique.isNotEmpty) {
            readableAddress = unique.join(', ');
          }
        }
      } catch (_) {
        // Fallback jika layanan geocoding perangkat tidak tersedia
      }

      if (!mounted) return;
      setState(() {
        _gpsLat = pos.latitude;
        _gpsLng = pos.longitude;
        _gpsAddressName = readableAddress ?? 'Lokasi GPS siap digunakan';
        if (readableAddress != null && readableAddress.isNotEmpty) {
          _addressCtrl.text = readableAddress;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil lokasi GPS: $e')),
      );
    } finally {
      if (mounted) setState(() => _isGettingGps = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total =
        widget.itemsToOrder.fold<double>(0, (s, i) => s + i.subtotal);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kirim Pesanan ke Kasir',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            ...widget.itemsToOrder.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${Formatters.number(item.quantity)} ${item.product.unit} x ${item.product.productName}',
                      ),
                    ),
                    Text(
                      Formatters.currency(item.subtotal),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (widget.canRemoveItems)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Colors.red,
                        ),
                        onPressed: () {
                          setState(() {
                            widget.itemsToOrder.remove(item);
                          });
                          widget.onRemoveItem(item.product.id);
                          if (widget.itemsToOrder.isEmpty && mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Estimasi',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  Formatters.currency(total),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'dine-in',
                  icon: Icon(Icons.storefront, size: 16),
                  label: Text('Ambil di Toko'),
                ),
                ButtonSegment(
                  value: 'delivery',
                  icon: Icon(Icons.local_shipping, size: 16),
                  label: Text('Pesan Antar'),
                ),
              ],
              selected: {_orderType},
              onSelectionChanged: (s) => setState(() {
                _orderType = s.first;
                _paymentMethod = _orderType == 'delivery' ? 'cod' : 'cash';
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Pemesan *'),
            ),
            if (_orderType == 'delivery') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _addressCtrl,
                maxLines: 2,
                minLines: 1,
                decoration: InputDecoration(
                  labelText: _paymentMethod == 'cod'
                      ? 'Alamat Pengiriman (Otomatis dari GPS / Edit)'
                      : 'Alamat Pengiriman *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'No. HP / WhatsApp *'),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Bayar Tunai'),
                  selected: _paymentMethod == 'cash',
                  onSelected: (_) => setState(() => _paymentMethod = 'cash'),
                ),
                ChoiceChip(
                  label: const Text('QRIS'),
                  selected: _paymentMethod == 'qris',
                  onSelected: (_) => setState(() => _paymentMethod = 'qris'),
                ),
                if (_orderType == 'delivery')
                  ChoiceChip(
                    label: const Text('COD'),
                    selected: _paymentMethod == 'cod',
                    onSelected: (_) => setState(() => _paymentMethod = 'cod'),
                  ),
              ],
            ),
            if (_orderType == 'delivery' && _paymentMethod == 'cod') ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFF059669),
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _gpsLat != null && _gpsLng != null
                                ? 'Lokasi GPS: ${_gpsAddressName ?? 'Lokasi GPS siap digunakan'}'
                                : 'Sertakan titik GPS agar alamat terisi otomatis & mudah ditemukan driver',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: _gpsLat != null
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: const Color(0xFF065F46),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _isGettingGps ? null : _fetchGpsLocation,
                      icon: _isGettingGps
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 16),
                      label: Text(
                        _isGettingGps
                            ? 'Mengambil Lokasi...'
                            : (_gpsLat != null
                                ? 'Perbarui Lokasi GPS'
                                : 'Ambil Lokasi GPS Saya'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk Kasir (Opsional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
              ),
              onPressed: _isSubmitting
                  ? null
                  : () async {
                      if (_nameCtrl.text.trim().isEmpty) return;
                      final hasAddress = _addressCtrl.text.trim().isNotEmpty ||
                          (_gpsLat != null && _gpsLng != null);
                      if (_orderType == 'delivery' &&
                          (!hasAddress || _phoneCtrl.text.trim().isEmpty)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Alamat (atau GPS) dan No. HP wajib diisi untuk Pesan Antar.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() => _isSubmitting = true);
                      try {
                        final rawAddr = _addressCtrl.text.trim();
                        final gpsSuffix = (_orderType == 'delivery' &&
                                _paymentMethod == 'cod' &&
                                _gpsLat != null &&
                                _gpsLng != null)
                            ? 'https://maps.google.com/?q=$_gpsLat,$_gpsLng'
                            : null;
                        final fullAddress = [
                          if (rawAddr.isNotEmpty) rawAddr,
                          if (gpsSuffix != null) 'GPS: $gpsSuffix',
                        ].join('\n');

                        final res = await context
                            .read<TransactionProvider>()
                            .submitCustomerOrder(
                              storeId: widget.store.id,
                              customerName: _nameCtrl.text.trim(),
                              orderType: _orderType,
                              paymentMethod: _paymentMethod,
                              deliveryAddress:
                                  fullAddress.isEmpty ? null : fullAddress,
                              deliveryPhone: _phoneCtrl.text.trim().isEmpty
                                  ? null
                                  : _phoneCtrl.text.trim(),
                              note: _noteCtrl.text.trim().isEmpty
                                  ? null
                                  : _noteCtrl.text.trim(),
                              items: widget.itemsToOrder
                                  .map((e) => {
                                        'product_id': e.product.id,
                                        'quantity': e.quantity,
                                      })
                                  .toList(),
                            );
                        if (context.mounted) Navigator.of(context).pop(res);
                      } catch (e) {
                        if (!mounted) return;
                        setState(() => _isSubmitting = false);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Gagal mengirim pesanan: $e'),
                            backgroundColor: Colors.red.shade700,
                          ),
                        );
                      }
                    },
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSubmitting
                    ? 'Mengirim ke Kasir...'
                    : 'Kirim Pesanan ke Kasir',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
