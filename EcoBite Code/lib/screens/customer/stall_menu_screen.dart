import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/menu_item.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../services/cart_service.dart';
import '../../utils/time_utils.dart';
import '../../utils/surplus_utils.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

enum MenuSortMode { cheapest, fastestPrep, alphabetical }

class StallMenuScreen extends StatefulWidget {
  final String stallId;
  const StallMenuScreen({super.key, required this.stallId});

  @override
  State<StallMenuScreen> createState() => _StallMenuScreenState();
}

class _StallMenuScreenState extends State<StallMenuScreen> {
  int _refreshTick = 0;
  Timer? _timer;
  int _priceTick = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() => _priceTick++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, double>> _buildEffectivePriceMap({
    required List<MenuItem> items,
    required String closeTime,
    required int lastOrderCutoffMins,
  }) async {
    final map = <String, double>{};
    for (final m in items) {
      map['${m.stallId}|${m.itemId}'] = SurplusUtils.effectivePriceNow(
        item: m,
        closeTime: closeTime,
        lastOrderCutoffMins: lastOrderCutoffMins,
      );
    }
    return map;
  }

  double _cartTotalLive(CartService cart, Map<String, double> priceMap) {
    double sum = 0;
    for (final c in cart.items) {
      final key = '${c.stallId}|${c.itemId}';
      final unit = priceMap[key] ?? c.price;
      sum += unit * c.quantity;
    }
    return sum;
  }

  final _search = TextEditingController();
  bool _surplusOnly = false;
  bool _availableOnly = false;
  MenuSortMode _sort = MenuSortMode.alphabetical;

  @override
  Widget build(BuildContext context) {
    final stallRepo = context.read<FirestoreStallRepo>();
    final cart = context.watch<CartService>();

    return AppScaffold(
      title: 'Menu',
      actions: [
        IconButton(
          onPressed: () => setState(() => _refreshTick++),
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
      child: FutureBuilder(
        key: ValueKey(_refreshTick),
        future: Future.wait([
          stallRepo.getStall(widget.stallId),
          stallRepo.menuForStall(widget.stallId),
        ]),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snap.data as List;
          final stall = data[0];
          final items = (data[1] as List).cast<MenuItem>();

          if (stall == null) {
            return const EmptyState(
              icon: Icons.store_mall_directory,
              title: 'Stall not found',
              subtitle: 'This stall may have been removed.',
            );
          }

          final canOrder = TimeUtils.canAcceptOrders(
            isOpen: stall.isOpen,
            openTime: stall.openTime,
            closeTime: stall.closeTime,
            lastOrderCutoffMins: stall.lastOrderCutoffMins,
          );

          final lastOrder = TimeUtils.lastOrderCutoffLabel(
            stall.closeTime,
            stall.lastOrderCutoffMins,
          );

          final query = _search.text.trim().toLowerCase();

          bool matches(MenuItem m) {
            if (query.isEmpty) return true;
            return m.name.toLowerCase().contains(query) ||
                m.itemId.toLowerCase().contains(query);
          }

          bool hasDeal(MenuItem m) {
            return SurplusUtils.hasDiscountNow(
              item: m,
              closeTime: stall.closeTime,
              lastOrderCutoffMins: stall.lastOrderCutoffMins,
            );
          }

          double effPrice(MenuItem m) {
            return SurplusUtils.effectivePriceNow(
              item: m,
              closeTime: stall.closeTime,
              lastOrderCutoffMins: stall.lastOrderCutoffMins,
            );
          }

          final filtered = items.where((m) {
            if (!matches(m)) return false;
            if (_surplusOnly && !hasDeal(m)) return false;
            if (_availableOnly && !(m.isAvailable && canOrder)) return false;
            return true;
          }).toList();

          filtered.sort((a, b) {
            if (_sort == MenuSortMode.cheapest) {
              return effPrice(a).compareTo(effPrice(b));
            }

            if (_sort == MenuSortMode.fastestPrep) {
              return a.prepMins.compareTo(b.prepMins);
            }

            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

          final deals = filtered.where(hasDeal).toList();
          final rest = filtered.where((m) => !hasDeal(m)).toList();

          Widget topBanner() {
            return AppCard(
              padding: const EdgeInsets.all(14),
              backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
              borderColor: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ===== Ordering status + badges =====
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          canOrder
                              ? 'Ordering open, last order: $lastOrder'
                              : 'Ordering closed, last order: $lastOrder',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      BadgePill(
                        text: canOrder ? 'Open' : 'Closed',
                        icon: canOrder ? Icons.check_circle : Icons.cancel,
                        bg: canOrder
                            ? Colors.green.withValues(alpha: 0.18)
                            : Colors.red.withValues(alpha: 0.18),
                        fg: canOrder
                            ? Colors.green.shade900
                            : Colors.red.shade900,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ===== Search bar =====
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search menu items',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ===== Filters =====
                  Row(
                    children: [
                      const Text(
                        'Filters',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const Spacer(),
                      if (_surplusOnly || _availableOnly)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _surplusOnly = false;
                            _availableOnly = false;
                          }),
                          icon: const Icon(Icons.clear),
                          label: const Text('Clear'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: [
                      FilterChip(
                        label: const Text('Surplus deals'),
                        selected: _surplusOnly,
                        avatar: Icon(
                          _surplusOnly ? Icons.check : Icons.local_offer,
                          size: 18,
                        ),
                        onSelected: (v) => setState(() => _surplusOnly = v),
                      ),
                      FilterChip(
                        label: const Text('Available now'),
                        selected: _availableOnly,
                        avatar: Icon(
                          _availableOnly ? Icons.check : Icons.schedule,
                          size: 18,
                        ),
                        onSelected: (v) => setState(() => _availableOnly = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // ===== Sort by =====
                  const Text(
                    'Sort by',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<MenuSortMode>(
                    segments: const [
                      ButtonSegment(
                        value: MenuSortMode.alphabetical,
                        label: Text('A to Z'),
                        icon: Icon(Icons.sort_by_alpha),
                      ),
                      ButtonSegment(
                        value: MenuSortMode.cheapest,
                        label: Text('Cheapest'),
                        icon: Icon(Icons.attach_money),
                      ),
                      ButtonSegment(
                        value: MenuSortMode.fastestPrep,
                        label: Text('Fastest'),
                        icon: Icon(Icons.timer),
                      ),
                    ],
                    selected: {_sort},
                    onSelectionChanged: (v) => setState(() => _sort = v.first),
                  ),
                ],
              ),
            );
          }

          Widget qtyStepper(MenuItem m, {required bool enabled}) {
            final qty = cart.quantityFor(m.itemId, m.stallId);

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: (!enabled || qty <= 0)
                      ? null
                      : () => cart.removeOneById(m.itemId, m.stallId),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  qty.toString(),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                IconButton(
                  onPressed: !enabled ? null : () => cart.add(m),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            );
          }

          Widget itemCard(MenuItem m) {
            final deal = hasDeal(m);
            final eff = effPrice(m);
            final available = m.isAvailable && canOrder;

            return AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // =========================
                  // Image (if any)
                  // =========================
                  if (m.imageUrl != null && m.imageUrl!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          m.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.black12,
                            alignment: Alignment.center,
                            child: const Icon(Icons.fastfood, size: 36),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // =========================
                  // Title + badges
                  // =========================
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (deal)
                        BadgePill(
                          text: 'Surplus',
                          icon: Icons.local_offer,
                          bg: Colors.orange.withValues(alpha: 0.18),
                          fg: Colors.orange.shade900,
                        ),
                      if (m.isVegetarian) ...[
                        const SizedBox(width: 8),
                        BadgePill(
                          text: 'Veg',
                          icon: Icons.eco,
                          bg: Colors.green.withValues(alpha: 0.14),
                          fg: Colors.green.shade900,
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 8),

                  // =========================
                  // Pricing
                  // =========================
                  if (!deal)
                    Text(
                      'S\$${m.price.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'S\$${m.price.toStringAsFixed(2)}',
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Now S\$${eff.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 6),
                  Text(
                    'Prep: ${m.prepMins} min',
                    style: const TextStyle(color: Colors.black54),
                  ),

                  const SizedBox(height: 10),

                  // =========================
                  // Availability + quantity
                  // =========================
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          available ? 'Available' : 'Unavailable',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: available
                                ? Colors.green.shade900
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      qtyStepper(m, enabled: available),
                    ],
                  ),

                  if (!canOrder) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Not accepting orders now.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }

          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.only(bottom: 92),
                children: [
                  topBanner(),
                  if (items.isEmpty)
                    const EmptyState(
                      icon: Icons.restaurant_menu,
                      title: 'No items yet',
                      subtitle: 'The stall has not added any menu items.',
                    )
                  else ...[
                    if (deals.isNotEmpty) ...[
                      const SectionHeader(title: 'Surplus deals'),
                      ...deals.map(itemCard),
                    ],
                    const SectionHeader(title: 'Menu'),
                    if (filtered.isEmpty)
                      const EmptyState(
                        icon: Icons.search_off,
                        title: 'No matching items',
                        subtitle: 'Try a different search or remove filters.',
                      )
                    else
                      ...rest.map(itemCard),
                  ],
                  const SizedBox(height: 14),
                ],
              ),
              if (!cart.isEmpty)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: FutureBuilder<Map<String, double>>(
                            key: ValueKey('live_total_$_priceTick'),
                            future: _buildEffectivePriceMap(
                              items: items,
                              closeTime: stall.closeTime,
                              lastOrderCutoffMins: stall.lastOrderCutoffMins,
                            ),
                            builder: (context, psnap) {
                              if (!psnap.hasData) {
                                return Text(
                                  'Items: ${cart.totalQty()} - Total: ...',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                );
                              }
                              final priceMap = psnap.data!;
                              final totalLive = _cartTotalLive(cart, priceMap);

                              return Text(
                                'Items: ${cart.totalQty()} - Total: S\$${totalLive.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              );
                            },
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              AppRoutes.cart,
                            ).then((_) => setState(() {}));
                          },
                          icon: const Icon(Icons.shopping_cart),
                          label: const Text('View cart'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
