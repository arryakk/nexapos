import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/modern_navigation.dart';
import '../../widgets/common/status_banner.dart';
import '../about/about_app_screen.dart';
import '../cashier/pos_screen.dart';
import '../chat/cashier_chat_list_screen.dart';
import 'tabs/analytics_tab.dart';
import 'tabs/discrepancies_tab.dart';
import 'tabs/financials_tab.dart';
import 'tabs/history_tab.dart';
import 'tabs/operational_tab.dart';
import 'tabs/products_tab.dart';
import 'tabs/restock_tab.dart';
import 'tabs/settings_tab.dart';
import 'tabs/staff_tab.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  TransactionProvider? _txProviderRef;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final auth = context.read<AuthProvider>();
    final storeId = auth.profile?.storeId;
    final uid = auth.profile?.id;
    if (storeId == null || uid == null) return;

    final txProvider = context.read<TransactionProvider>();
    _txProviderRef = txProvider;
    txProvider.watchStoreTransactions(storeId);

    await Future.wait([
      context
          .read<ProductProvider>()
          .loadProducts(storeId, isOnline: auth.isOnline),
      txProvider.loadTransactions(storeId: storeId),
      context.read<AdminProvider>().loadAll(storeId),
      context.read<ChatProvider>().loadStoreConversations(
            storeId: storeId,
            currentUserId: uid,
          ),
    ]);
  }

  @override
  void dispose() {
    _txProviderRef?.stopWatchingStoreTransactions();
    super.dispose();
  }

  Widget _buildBody() {
    return switch (_selectedIndex) {
      0 => const ProductsTab(),
      1 => const RestockTab(),
      2 => const StaffTab(),
      3 => const HistoryTab(),
      4 => const AnalyticsTab(),
      5 => const FinancialsTab(),
      6 => const OperationalTab(),
      7 => const DiscrepanciesTab(),
      8 => const CashierChatListScreen(),
      9 => const SettingsTab(),
      _ => const AboutAppScreen(showAppBar: false),
    };
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final chatProvider = context.read<ChatProvider>();
    final ok = await showAppConfirmDialog(
      context,
      title: 'Keluar Sistem',
      message: 'Anda yakin ingin logout?',
      confirmLabel: 'Logout',
    );
    if (!ok || !mounted) return;
    await chatProvider.disposeAll();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final prodProvider = context.watch<ProductProvider>();
    final txProvider = context.watch<TransactionProvider>();
    final chatUnread = context.watch<ChatProvider>().totalUnreadCount;
    final incomingOrders = txProvider.incomingCustomerOrders.length;
    final profile = auth.profile;
    final store = auth.store;
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    final navItems = [
      const SidebarNavItem(
        label: 'Produk',
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2,
        section: 'Toko & Katalog',
      ),
      const SidebarNavItem(
        label: 'Restok',
        icon: Icons.add_box_outlined,
        activeIcon: Icons.add_box,
        section: 'Toko & Katalog',
      ),
      const SidebarNavItem(
        label: 'Staff',
        icon: Icons.people_outline,
        activeIcon: Icons.people,
        section: 'Toko & Katalog',
      ),
      SidebarNavItem(
        label: 'Riwayat',
        icon: Icons.history_rounded,
        activeIcon: Icons.history_rounded,
        section: 'Laporan & Keuangan',
        badgeCount: incomingOrders,
      ),
      const SidebarNavItem(
        label: 'Analisa',
        icon: Icons.bar_chart_rounded,
        activeIcon: Icons.bar_chart_rounded,
        section: 'Laporan & Keuangan',
      ),
      const SidebarNavItem(
        label: 'Keuangan',
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet,
        section: 'Laporan & Keuangan',
      ),
      const SidebarNavItem(
        label: 'Operasional',
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        section: 'Laporan & Keuangan',
      ),
      const SidebarNavItem(
        label: 'Selisih',
        icon: Icons.warning_amber_outlined,
        activeIcon: Icons.warning_amber_rounded,
        section: 'Laporan & Keuangan',
      ),
      SidebarNavItem(
        label: 'Chat Pelanggan',
        icon: Icons.chat_bubble_outline,
        activeIcon: Icons.chat_bubble,
        section: 'Komunikasi & Sistem',
        badgeCount: chatUnread,
      ),
      const SidebarNavItem(
        label: 'Pengaturan',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings,
        section: 'Komunikasi & Sistem',
      ),
      const SidebarNavItem(
        label: 'Informasi Aplikasi',
        icon: Icons.info_outline_rounded,
        activeIcon: Icons.info_rounded,
        section: 'Komunikasi & Sistem',
      ),
    ];

    final now = DateTime.now();
    final todayTxs = txProvider.transactions.where((t) {
      final d = t.createdAt.toLocal();
      return t.transactionStatus != 'cancelled' &&
          d.year == now.year &&
          d.month == now.month &&
          d.day == now.day;
    }).toList();
    final todayRevenue =
        todayTxs.fold<double>(0, (sum, t) => sum + t.total);
    final lowStockCount = prodProvider.products
        .where((p) => p.isLowStock || p.isOutOfStock)
        .length;

    Widget buildSidebar({bool closeDrawerOnTap = false}) {
      return ModernSidebar(
        title: store?.storeName ?? 'NexaPos',
        subtitle: profile?.fullName ?? '',
        roleLabel: profile?.role ?? 'admin',
        items: navItems,
        selectedIndex: _selectedIndex,
        onSelect: (idx) {
          setState(() => _selectedIndex = idx);
          if (closeDrawerOnTap && mounted) {
            Navigator.of(context).pop();
          }
        },
        footerAction: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
          ),
            onPressed: () {
              if (closeDrawerOnTap) Navigator.of(context).pop();
              Navigator.of(context).push(
                smoothFadeSlideRoute(const PosScreen()),
              );
            },
          icon: const Icon(Icons.point_of_sale, size: 18),
          label: const Text('Buka Mode POS'),
        ),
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
                        navItems[_selectedIndex].label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        '${store?.storeName ?? 'NexaPos'} • ${profile?.fullName ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (!isWide)
                      FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(context).push(
                            smoothFadeSlideRoute(const PosScreen()),
                          );
                        },
                        icon: const Icon(Icons.point_of_sale, size: 18),
                        label: const Text('POS'),
                      ),
                    IconButton(
                      tooltip: 'Refresh Data',
                      onPressed: _loadData,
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
                const StatusBanner(),
                if (_selectedIndex != 10)
                  ModernNavTabsBar(
                    items: navItems,
                    selectedIndex: _selectedIndex,
                    onSelect: (idx) => setState(() => _selectedIndex = idx),
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: _selectedIndex != 8 && _selectedIndex != 10
                      ? AnimatedEntrance(
                          offsetY: 8,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _KpiCard(
                                    icon: Icons.payments_outlined,
                                    label: 'Omzet Hari Ini',
                                    value: Formatters.currency(todayRevenue),
                                    color: const Color(0xFF059669),
                                    bgColor: const Color(0xFFECFDF5),
                                  ),
                                  const SizedBox(width: 10),
                                  _KpiCard(
                                    icon: Icons.receipt_long_outlined,
                                    label: 'Transaksi Hari Ini',
                                    value: '${todayTxs.length} trx',
                                    color: const Color(0xFF2563EB),
                                    bgColor: const Color(0xFFEFF6FF),
                                  ),
                                  const SizedBox(width: 10),
                                  _KpiCard(
                                    icon: Icons.inventory_2_outlined,
                                    label: 'Total Produk',
                                    value:
                                        '${prodProvider.products.length} item',
                                    color: const Color(0xFF475569),
                                    bgColor: Colors.white,
                                  ),
                                  if (lowStockCount > 0) ...[
                                    const SizedBox(width: 10),
                                    _KpiCard(
                                      icon: Icons.warning_amber_rounded,
                                      label: 'Stok Menipis/Habis',
                                      value: '$lowStockCount item',
                                      color: const Color(0xFFD97706),
                                      bgColor: const Color(0xFFFFFBEB),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Expanded(
                  child: SmoothTabSwitcher(
                    tabKey: _selectedIndex,
                    child: _buildBody(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
