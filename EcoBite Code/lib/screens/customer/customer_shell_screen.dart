import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../services_fs/auth_service_fs.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/confirm_dialog.dart';

import 'customer_home_screen.dart';
import 'cart_screen.dart';
import 'my_orders_screen.dart';
import 'subscription_screen.dart';

class CustomerShellScreen extends StatefulWidget {
  final int initialIndex;

  const CustomerShellScreen({super.key, this.initialIndex = 0});

  @override
  State<CustomerShellScreen> createState() => _CustomerShellScreenState();
}

class _CustomerShellScreenState extends State<CustomerShellScreen> {
  late int _index;
  int _refreshTick = 0;

  void _refresh() => setState(() => _refreshTick++);

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 3);
  }

  @override
  void didUpdateWidget(covariant CustomerShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      _index = widget.initialIndex.clamp(0, 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthServiceFS>();

    final pages = <Widget>[
      CustomerHomeScreen(refreshTick: _refreshTick),
      CartScreen(refreshTick: _refreshTick),
      MyOrdersScreen(refreshTick: _refreshTick),
      SubscriptionScreen(refreshTick: _refreshTick),
    ];

    return AppScaffold(
      title: _title(_index),
      subtitle: _subtitle(_index),
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Reload',
        ),
        IconButton(
          onPressed: () async {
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
            if (!context.mounted) return;

            Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.roleSelect,
              (_) => false,
            );
          },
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
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront),
            label: 'Stalls',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart_outlined),
            activeIcon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.workspace_premium_outlined),
            activeIcon: Icon(Icons.workspace_premium),
            label: 'Fast Queue',
          ),
        ],
      ),
      child: IndexedStack(index: _index, children: pages),
    );
  }

  String _title(int i) {
    switch (i) {
      case 0:
        return 'Stalls';
      case 1:
        return 'Cart';
      case 2:
        return 'Orders';
      case 3:
        return 'Fast Queue';
      default:
        return 'EcoBite';
    }
  }

  String? _subtitle(int i) {
    if (i == 0) return 'Find the fastest queue';
    if (i == 3) return 'Skip the queue for unstarted orders';
    return null;
  }
}
