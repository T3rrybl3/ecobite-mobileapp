import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/menu_item.dart';
import '../../models/order.dart' as model;
import '../../services/cart_service.dart';
import '../../services_fs/order_service_fs.dart';
import '../../state/session_state.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';

class MyOrdersScreen extends StatefulWidget {
  final int refreshTick;

  const MyOrdersScreen({super.key, required this.refreshTick});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  int _tick = 0;
  bool _reorderLoading = false;

  void _refresh() => setState(() => _tick++);

  @override
  void didUpdateWidget(covariant MyOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _refresh();
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<MenuItem?> _fetchMenuItem(String stallId, String itemId) async {
    final doc = await FirebaseFirestore.instance
        .collection('stalls')
        .doc(stallId)
        .collection('menuItems')
        .doc(itemId)
        .get();

    if (!doc.exists) return null;
    return MenuItem.fromMap(doc.data()!);
  }

  Future<void> _reorder(model.Order o, CartService cart) async {
    if (_reorderLoading) return;

    setState(() => _reorderLoading = true);

    int addedCount = 0;
    final missing = <String>[];
    final unavailable = <String>[];

    for (final it in o.items) {
      final itemId = it.itemId;
      final menu = await _fetchMenuItem(o.stallId, itemId);

      if (menu == null) {
        missing.add(it.name);
        continue;
      }

      if (!menu.isAvailable) {
        unavailable.add(menu.name);
        continue;
      }

      cart.addWithPrefs(
        menu,
        qty: it.quantity,
        selectedPrefs: it.selectedPrefs,
      );
      addedCount += it.quantity;
    }

    if (!mounted) return;
    setState(() => _reorderLoading = false);

    if (addedCount == 0) {
      if (missing.isNotEmpty || unavailable.isNotEmpty) {
        _snack('Cannot reorder, items are missing or unavailable.');
      } else {
        _snack('Cannot reorder this order.');
      }
      return;
    }

    if (missing.isNotEmpty) {
      _snack('Some items no longer exist: ${missing.join(', ')}');
    } else if (unavailable.isNotEmpty) {
      _snack('Some items are unavailable: ${unavailable.join(', ')}');
    } else {
      _snack('Added to cart.');
    }

    // This now opens the shell on the Cart tab (router step 2)
    Navigator.pushNamed(context, AppRoutes.cart);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionState>();
    final orderService = context.read<OrderServiceFS>();
    final cart = context.read<CartService>();

    final customerId = (session.role == SessionRole.customer)
        ? session.uid
        : null;
    if (customerId == null) {
      return const Center(child: Text('Not logged in'));
    }

    return FutureBuilder<List<model.Order>>(
      key: ValueKey(_tick),
      future: orderService.customerOrders(customerId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final orders = snap.data!;

        final current = orders
            .where(
              (o) =>
                  o.status == model.OrderStatus.queued ||
                  o.status == model.OrderStatus.preparing ||
                  o.status == model.OrderStatus.ready,
            )
            .toList();

        final past = orders
            .where(
              (o) =>
                  o.status == model.OrderStatus.collected ||
                  o.status == model.OrderStatus.cancelled,
            )
            .toList();

        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Current'),
                  Tab(text: 'Past'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildCurrentList(current),
                    _buildPastList(past, cart),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCurrentList(List<model.Order> orders) {
    if (orders.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long,
        title: 'No current orders',
        subtitle: 'New orders will appear here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: orders.map((o) {
        final showCode = o.status == model.OrderStatus.ready;

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusChip(status: o.status),
                  const SizedBox(width: 8),
                  if (o.isFastQueue) const Chip(label: Text('Fast Queue')),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Order: ${o.orderId}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              Text(
                'Work: ${o.workMins} mins',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              const Text(
                'Items',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              ...o.items.map((it) {
                final prefs = it.selectedPrefs;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('- ${it.name} x${it.quantity}'),
                    if (prefs.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 2),
                        child: Text(
                          'Prefs: ${prefs.join(", ")}',
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 10),
              if (o.status == model.OrderStatus.cancelled)
                Text(o.cancelMessage ?? 'Cancelled')
              else
                Text(
                  showCode
                      ? 'Collection code: ${o.pickupCode}'
                      : 'Collection code: available when Ready',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPastList(List<model.Order> orders, CartService cart) {
    if (orders.isEmpty) {
      return const EmptyState(
        icon: Icons.history,
        title: 'No past orders',
        subtitle: 'Collected and cancelled orders will appear here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: orders.map((o) {
        final sub = (o.status == model.OrderStatus.cancelled)
            ? (o.cancelMessage ?? 'Cancelled')
            : 'Collected';

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusChip(status: o.status),
                  const SizedBox(width: 8),
                  if (o.isFastQueue) const Chip(label: Text('Fast Queue')),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Order: ${o.orderId}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              Text(sub, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              const Text(
                'Items',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              ...o.items.map((it) {
                final prefs = it.selectedPrefs;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('- ${it.name} x${it.quantity}'),
                    if (prefs.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 2),
                        child: Text(
                          'Prefs: ${prefs.join(", ")}',
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 12),
              PrimaryButton(
                text: _reorderLoading ? 'Reordering...' : 'Reorder',
                icon: Icons.refresh,
                onPressed: _reorderLoading ? null : () => _reorder(o, cart),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
