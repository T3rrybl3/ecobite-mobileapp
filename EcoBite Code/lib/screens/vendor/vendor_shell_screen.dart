import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../services_fs/auth_service_fs.dart';
import '../../services_fs/vendor_service_fs.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/confirm_dialog.dart';

import 'vendor_dashboard_screen.dart';
import 'vendor_completed_orders_screen.dart';
import 'vendor_verify_code_screen.dart';
import 'vendor_settings_screen.dart';
import 'vendor_menu_manage_screen.dart';

class VendorShellScreen extends StatefulWidget {
  final int initialIndex;
  const VendorShellScreen({super.key, this.initialIndex = 0});

  @override
  State<VendorShellScreen> createState() => _VendorShellScreenState();
}

class _VendorShellScreenState extends State<VendorShellScreen> {
  late int _index;
  int _refreshTick = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 4);
  }

  void _refresh() => setState(() => _refreshTick++);

  String _titleFor(int i) {
    switch (i) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Completed';
      case 2:
        return 'Verify code';
      case 3:
        return 'Settings';
      case 4:
        return 'Menu';
      default:
        return 'Vendor';
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthServiceFS>();

    final ok = await showConfirmDialog(
      context: context,
      title: 'Log out',
      message: 'Are you sure you want to log out of EcoBite...',
      confirmText: 'Log out',
      icon: Icons.logout,
      confirmColor: Theme.of(context).colorScheme.primary,
    );

    if (ok != true) return;

    auth.logout();
    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.roleSelect,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendorService = context.read<VendorServiceFS>();

    return FutureBuilder<String?>(
      key: ValueKey('stall_${_refreshTick}'),
      future: vendorService.currentStallId(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const AppScaffold(
            title: 'Vendor',
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final stallId = snap.data;
        if (stallId == null) {
          return const AppScaffold(
            title: 'Vendor',
            child: Center(child: Text('Not logged in')),
          );
        }

        final pages = <Widget>[
          KeyedSubtree(
            key: ValueKey('tab_0_$_refreshTick'),
            child: const VendorDashboardTab(),
          ),
          KeyedSubtree(
            key: ValueKey('tab_1_$_refreshTick'),
            child: VendorCompletedOrdersTab(stallId: stallId),
          ),
          KeyedSubtree(
            key: ValueKey('tab_2_$_refreshTick'),
            child: const VendorVerifyCodeTab(),
          ),
          KeyedSubtree(
            key: ValueKey('tab_3_$_refreshTick'),
            child: const VendorSettingsTab(),
          ),
          KeyedSubtree(
            key: ValueKey('tab_4_$_refreshTick'),
            child: VendorMenuManageScreen(stallId: stallId),
          ),
        ];

        return AppScaffold(
          title: 'Vendor ${_titleFor(_index)}',
          actions: [
            IconButton(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
            ),
            IconButton(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              tooltip: 'Logout',
            ),
          ],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _index,
            type: BottomNavigationBarType.fixed,
            onTap: (i) => setState(() => _index = i),
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_outlined),
                activeIcon: Icon(Icons.dashboard),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.history_outlined),
                activeIcon: Icon(Icons.history),
                label: 'Completed',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.verified_outlined),
                activeIcon: Icon(Icons.verified),
                label: 'Verify',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.settings_outlined),
                activeIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.restaurant_menu_outlined),
                activeIcon: Icon(Icons.restaurant_menu),
                label: 'Menu',
              ),
            ],
          ),
          child: IndexedStack(index: _index, children: pages),
        );
      },
    );
  }
}
