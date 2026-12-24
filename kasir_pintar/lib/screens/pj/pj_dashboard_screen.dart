import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/modern_navigation.dart';
import '../admin/tabs/operational_tab.dart';
import '../admin/tabs/restock_tab.dart';

class PjDashboardScreen extends StatefulWidget {
  const PjDashboardScreen({super.key});

  @override
  State<PjDashboardScreen> createState() => _PjDashboardScreenState();
}

class _PjDashboardScreenState extends State<PjDashboardScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final auth = context.read<AuthProvider>();
    final storeId = auth.profile?.storeId;
    if (storeId == null) return;
    await Future.wait([
      context.read<ProductProvider>().loadProducts(storeId, isOnline: auth.isOnline),
      context.read<AdminProvider>().loadAll(storeId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard PJ Operasional',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            Text(
              '${auth.store?.storeName ?? ''} • ${auth.profile?.fullName ?? ''}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(onPressed: _loadData, icon: const Icon(Icons.refresh)),
          IconButton(
            onPressed: () async {
              final ok = await showAppConfirmDialog(
                context,
                title: 'Logout',
                message: 'Keluar dari akun PJ Operasional?',
                confirmLabel: 'Logout',
              );
              if (ok && mounted) await auth.signOut();
            },
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
        ],
      ),
      body: SmoothTabSwitcher(
        tabKey: _tabIndex,
        child: _tabIndex == 0 ? const OperationalTab() : const RestockTab(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Biaya Operasional',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_box_outlined),
            selectedIcon: Icon(Icons.add_box),
            label: 'Restok Barang',
          ),
        ],
      ),
    );
  }
}
