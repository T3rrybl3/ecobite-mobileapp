import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/cart_service.dart';
import '../../services_fs/order_service_fs.dart';
import '../../state/session_state.dart';
import '../../app_router.dart';

import '../../repos/firestore/firestore_stall_repo.dart';
import '../../utils/surplus_utils.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../models/cart_item.dart';
import '../../models/customer.dart';

class _CartLine {
  final String key;
  final double unitPrice;
  final bool discountActive;
  final bool missing;
  final String displayName;

  const _CartLine({
    required this.key,
    required this.unitPrice,
    required this.discountActive,
    required this.missing,
    required this.displayName,
  });
}

class _CartTotals {
  final Map<String, _CartLine> pricing;
  final double subtotal;
  final bool eligibleFirstOrderDiscount;
  final double firstOrderDiscountAmount;
  final double finalTotal;

  const _CartTotals({
    required this.pricing,
    required this.subtotal,
    required this.eligibleFirstOrderDiscount,
    required this.firstOrderDiscountAmount,
    required this.finalTotal,
  });
}

class CartScreen extends StatefulWidget {
  final int refreshTick;

  const CartScreen({super.key, required this.refreshTick});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _loading = false;
  int _tick = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() => _tick++);
    });
  }

  @override
  void didUpdateWidget(covariant CartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(() => _tick++);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<Map<String, _CartLine>> _buildPricingMap(
    CartService cart,
    FirestoreStallRepo stallRepo,
  ) async {
    final map = <String, _CartLine>{};
    final stallCache = <String, dynamic>{};

    Future<dynamic> getStallCached(String stallId) async {
      if (stallCache.containsKey(stallId)) return stallCache[stallId];
      final s = await stallRepo.getStall(stallId);
      stallCache[stallId] = s;
      return s;
    }

    final futures = cart.items.map((c) async {
      final key = '${c.stallId}|${c.itemId}';

      final menu = await stallRepo.getMenuItem(c.stallId, c.itemId);
      final stall = await getStallCached(c.stallId);

      if (menu == null || stall == null) {
        map[key] = _CartLine(
          key: key,
          unitPrice: c.price,
          discountActive: false,
          missing: true,
          displayName: c.name,
        );
        return;
      }

      final eff = SurplusUtils.effectivePriceNow(
        item: menu,
        closeTime: stall.closeTime,
        lastOrderCutoffMins: stall.lastOrderCutoffMins,
      );

      final disc = SurplusUtils.hasDiscountNow(
        item: menu,
        closeTime: stall.closeTime,
        lastOrderCutoffMins: stall.lastOrderCutoffMins,
      );

      map[key] = _CartLine(
        key: key,
        unitPrice: eff,
        discountActive: disc,
        missing: false,
        displayName: menu.name,
      );
    }).toList();

    await Future.wait(futures);
    return map;
  }

  double _cartSubtotalWith(Map<String, _CartLine> pricing, CartService cart) {
    double sum = 0;
    for (final c in cart.items) {
      final key = '${c.stallId}|${c.itemId}';
      final unit = pricing[key]?.unitPrice ?? c.price;
      sum += unit * c.quantity;
    }
    return sum;
  }

  Future<_CartTotals> _loadTotals({
    required String? customerId,
    required CartService cart,
    required FirestoreStallRepo stallRepo,
    required OrderServiceFS orderService,
  }) async {
    final pricing = await _buildPricingMap(cart, stallRepo);
    final subtotal = _cartSubtotalWith(pricing, cart);

    bool eligible = false;
    double discountAmt = 0;

    if (customerId != null) {
      Customer? c;
      try {
        c = await orderService.customers.getById(customerId);
      } catch (_) {
        c = null;
      }

      if (c != null && c.firstPurchaseDiscountUsed == false) {
        final existingOrders = await orderService.customerOrders(customerId);
        final neverOrderedBefore = existingOrders.isEmpty;

        if (neverOrderedBefore && subtotal > 0) {
          eligible = true;
          discountAmt = (subtotal * 0.05);
          discountAmt = double.parse(discountAmt.toStringAsFixed(2));
        }
      }
    }

    final finalTotal = (subtotal - discountAmt);
    return _CartTotals(
      pricing: pricing,
      subtotal: subtotal,
      eligibleFirstOrderDiscount: eligible,
      firstOrderDiscountAmount: discountAmt,
      finalTotal: double.parse(finalTotal.toStringAsFixed(2)),
    );
  }

  Future<void> _editPrefsForCartItem(CartItem c) async {
    final cart = context.read<CartService>();
    final stallRepo = context.read<FirestoreStallRepo>();

    final menu = await stallRepo.getMenuItem(c.stallId, c.itemId);
    if (!mounted) return;

    if (menu == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Item not found anymore.')));
      return;
    }

    final options = menu.preferenceOptions;
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No preferences available for this item.'),
        ),
      );
      return;
    }

    final selected = cart.prefsFor(c.itemId, c.stallId).toSet();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Preferences: ${menu.name}'),
          content: StatefulBuilder(
            builder: (context, setLocal) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: options.map((opt) {
                    final v = selected.contains(opt);
                    return CheckboxListTile(
                      value: v,
                      onChanged: (x) {
                        setLocal(() {
                          if (x == true) {
                            selected.add(opt);
                          } else {
                            selected.remove(opt);
                          }
                        });
                      },
                      title: Text(opt),
                      controlAffinity: ListTileControlAffinity.leading,
                    );
                  }).toList(),
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      cart.setPrefsFor(c.itemId, c.stallId, selected.toList());
      if (!mounted) return;
      setState(() => _tick++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartService>();
    final orderService = context.read<OrderServiceFS>();
    final session = context.read<SessionState>();
    final stallRepo = context.read<FirestoreStallRepo>();

    final customerId = (session.role == SessionRole.customer) ? session.uid
        : null;

    return FutureBuilder<_CartTotals>(
      key: ValueKey(_tick),
      future: _loadTotals(
        customerId: customerId,
        cart: cart,
        stallRepo: stallRepo,
        orderService: orderService,
      ),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final totals = snap.data!;
        final pricing = totals.pricing;
        final subtotal = totals.subtotal;

        final eligible = totals.eligibleFirstOrderDiscount;
        final discountAmt = totals.firstOrderDiscountAmount;
        final finalTotal = totals.finalTotal;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const SectionHeader(title: 'Items'),
            if (cart.isEmpty)
              const EmptyState(
                icon: Icons.shopping_cart_outlined,
                title: 'Cart is empty',
                subtitle: 'Add items to place an order.',
              ),
            if (!cart.isEmpty)
              ...cart.items.map((c) {
                final key = '${c.stallId}|${c.itemId}';
                final line = pricing[key];

                final missing = line?.missing == true;
                final unit = line?.unitPrice ?? c.price;
                final disc = line?.discountActive == true;
                final prefs = cart.prefsFor(c.itemId, c.stallId);

                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${line?.displayName ?? c.name} x${c.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              cart.removeOne(c);
                              setState(() => _tick++);
                            },
                            icon: const Icon(Icons.remove_circle),
                            label: const Text('Remove'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Work: ${c.workMins} mins',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      if (missing)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Item no longer exists. Remove it to place order.',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else if (disc)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Surplus active now - S\$${unit.toStringAsFixed(2)} each',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('S\$${unit.toStringAsFixed(2)} each'),
                        ),
                      if (!missing) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                prefs.isEmpty ? 'Preferences: None'
                                    : 'Preferences: ${prefs.join(", ")}',
                                style: const TextStyle(color: Colors.black54),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: () => _editPrefsForCartItem(c),
                              child: const Text('Edit'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            const SectionHeader(title: 'Summary'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Subtotal: S\$${subtotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  if (eligible) ...[
                    const SizedBox(height: 4),
                    Text(
                      'First order discount (5%): -S\$${discountAmt.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total: S\$${finalTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Text(
                      'Total: S\$${subtotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              text: _loading ? 'Placing...' : 'Place order',
              icon: Icons.receipt_long,
              onPressed: (customerId == null || cart.isEmpty || _loading) ? null
                  : () async {
                      final confirm = await showConfirmDialog(
                        context: context,
                        title: 'Confirm order',
                        confirmText: 'Place order',
                        cancelText: 'Cancel',
                        icon: Icons.receipt_long,
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your cart will be split by stall into separate orders.',
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Subtotal: S\$${subtotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (eligible) ...[
                              const SizedBox(height: 6),
                              Text(
                                'First order discount (5%): -S\$${discountAmt.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Total to pay: S\$${finalTotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 6),
                              Text(
                                'Total to pay: S\$${subtotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            const Text(
                              'Note: Surplus prices can change before checkout.',
                              style: TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      );

                      if (confirm != true) return;

                      setState(() => _loading = true);

                      final err = await orderService.validateCartCanPlace(
                        cart,
                      );
                      if (!mounted) return;

                      if (err != null) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(err)));
                        setState(() => _loading = false);
                        return;
                      }

                      try {
                        await orderService.placeOrdersFromCart(
                          customerId: customerId,
                          cart: cart,
                        );

                        if (!mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Orders placed (split by stall).',
                            ),
                          ),
                        );

                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          AppRoutes.myOrders,
                          (route) =>
                              route.settings.name == AppRoutes.customerHome ||
                              route.isFirst,
                        );
                      } catch (e) {
                        String msg;

                        if (e is StateError) {
                          final m = e.message;
                          msg =
                              (m.toString().trim().isEmpty ||
                                      m.toString() == 'null') ? 'Something went wrong while placing your order.'
                                  : m.toString();
                        } else {
                          msg = e.toString();
                          if (msg.trim().isEmpty || msg == 'null') {
                            msg =
                                'Something went wrong while placing your order.';
                          }
                        }

                        if (!mounted) return;
                        // ignore: avoid_print
                        print('Place order error: $e');

                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(msg)));
                        setState(() => _loading = false);
                      }
                    },
            ),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}
