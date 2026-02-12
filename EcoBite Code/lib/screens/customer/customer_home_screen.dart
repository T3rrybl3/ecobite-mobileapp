import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/order.dart' as model;
import '../../repos/firestore/firestore_order_repo.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../services/estimate_service.dart';
import '../../services_fs/auth_service_fs.dart';
import '../../utils/time_utils.dart';
import '../../widgets/app_card.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton_box.dart';

enum StallSortMode { shortestWait, alphabetical }

class CustomerHomeScreen extends StatefulWidget {
  final int refreshTick;

  const CustomerHomeScreen({super.key, required this.refreshTick});
  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int _refreshTick = 0;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  bool _openOnly = false;
  bool _halalOnly = false;
  StallSortMode _sort = StallSortMode.alphabetical;

  void _refresh() => setState(() => _refreshTick++);

  @override
  void didUpdateWidget(covariant CustomerHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _refresh();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool _canOrderForStall(dynamic s) {
    return TimeUtils.canAcceptOrders(
      isOpen: s.isOpen,
      openTime: s.openTime,
      closeTime: s.closeTime,
      lastOrderCutoffMins: s.lastOrderCutoffMins,
    );
  }

  List<dynamic> _applyFilter({
    required List<dynamic> stalls,
    required String query,
  }) {
    final q = query.trim().toLowerCase();

    return stalls.where((s) {
      final match =
          s.name.toLowerCase().contains(q) ||
          s.location.toLowerCase().contains(q) ||
          s.stallId.toLowerCase().contains(q);

      if (!match) return false;
      if (_openOnly && !_canOrderForStall(s)) return false;
      if (_halalOnly && s.halalApproved != true) return false;
      return true;
    }).toList();
  }

  Future<Map<String, List<model.Order>>> _loadOrdersByStall({
    required List<dynamic> stalls,
    required FirestoreOrderRepo orderRepo,
  }) async {
    final futures = stalls.map((s) async {
      final list = await orderRepo.ordersByStall(s.stallId);
      return MapEntry(s.stallId as String, list);
    }).toList();

    final entries = await Future.wait(futures);
    return Map<String, List<model.Order>>.fromEntries(entries);
  }

  @override
  Widget build(BuildContext context) {
    final stallRepo = context.read<FirestoreStallRepo>();
    final orderRepo = context.read<FirestoreOrderRepo>();
    final est = context.read<EstimateService>();
    final auth = context.read<AuthServiceFS>();

    return FutureBuilder(
      key: ValueKey('base_${_refreshTick}'),
      future: Future.wait([auth.currentCustomer(), stallRepo.allStalls()]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snap.data as List;
        final customer = data[0];
        final stalls = (data[1] as List).cast<dynamic>();

        final premiumActive = customer?.premiumActive == true;
        final query = _search.text;

        final filtered = _applyFilter(stalls: stalls, query: query);
        final openCount = stalls.where((s) => _canOrderForStall(s)).length;

        return FutureBuilder<Map<String, List<model.Order>>>(
          key: ValueKey(
            'orders_${_refreshTick}_${_openOnly}_${_halalOnly}_${_sort}',
          ),

          future: _loadOrdersByStall(stalls: filtered, orderRepo: orderRepo),
          builder: (context, osnap) {
            final ordersByStall = osnap.data;

            int waitMinsFor(dynamic s) {
              if (ordersByStall == null) return 999999;
              final orders = ordersByStall[s.stallId] ?? const <model.Order>[];
              return est.stallQueuedWorkMins(orders);
            }

            filtered.sort((a, b) {
              final aOpen = _canOrderForStall(a);
              final bOpen = _canOrderForStall(b);

              if (aOpen != bOpen) return aOpen ? -1 : 1;

              if (_sort == StallSortMode.alphabetical) {
                return a.name.toLowerCase().compareTo(b.name.toLowerCase());
              }

              final w = waitMinsFor(a).compareTo(waitMinsFor(b));
              if (w != 0) return w;

              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });

            String listTitle() => _sort == StallSortMode.shortestWait
                ? 'Shortest wait'
                : 'All stalls (A to Z)';

            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                padding: const EdgeInsets.all(12),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  // ===== NON-CLICKABLE CONTROL PANEL =====
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceVariant,
                    borderColor: Colors.transparent,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                premiumActive
                                    ? 'Fast Queue Active'
                                    : 'Standard user',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            BadgePill(
                              text: '$openCount open',
                              icon: Icons.store,
                              bg: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.14),
                              fg: Theme.of(context).colorScheme.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _search,
                          focusNode: _searchFocus,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search stalls or locations',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: _search.text.trim().isEmpty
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
                        Row(
                          children: [
                            const Text(
                              'Filters',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            const Spacer(),
                            if (_openOnly || _halalOnly)
                              TextButton.icon(
                                onPressed: () => setState(() {
                                  _openOnly = false;
                                  _halalOnly = false;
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
                              label: const Text('Open now'),
                              selected: _openOnly,
                              avatar: Icon(
                                _openOnly ? Icons.check : Icons.schedule,
                                size: 18,
                              ),
                              onSelected: (v) => setState(() => _openOnly = v),
                            ),
                            FilterChip(
                              label: const Text('Halal approved'),
                              selected: _halalOnly,
                              avatar: Icon(
                                _halalOnly ? Icons.check : Icons.verified,
                                size: 18,
                              ),
                              onSelected: (v) => setState(() => _halalOnly = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Sort by',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<StallSortMode>(
                          segments: const [
                            ButtonSegment(
                              value: StallSortMode.alphabetical,
                              label: Text('A to Z'),
                              icon: Icon(Icons.sort_by_alpha),
                            ),
                            ButtonSegment(
                              value: StallSortMode.shortestWait,
                              label: Text('Shortest wait'),
                              icon: Icon(Icons.timer),
                            ),
                          ],
                          selected: {_sort},
                          onSelectionChanged: (v) =>
                              setState(() => _sort = v.first),
                        ),
                      ],
                    ),
                  ),

                  SectionHeader(title: listTitle()),

                  if (filtered.isEmpty)
                    const EmptyState(
                      icon: Icons.store_mall_directory,
                      title: 'No stalls found',
                      subtitle: 'Try a different search or remove filters.',
                    )
                  else if (ordersByStall == null)
                    ...List.generate(
                      filtered.length.clamp(1, 6),
                      (_) => const AppCard(
                        child: SkeletonBox(height: 80, width: double.infinity),
                      ),
                    )
                  else
                    ...filtered.map((s) {
                      final canOrder = _canOrderForStall(s);
                      final lastOrder = TimeUtils.lastOrderCutoffLabel(
                        s.closeTime,
                        s.lastOrderCutoffMins,
                      );

                      final mins = est.stallQueuedWorkMins(
                        ordersByStall[s.stallId] ?? const <model.Order>[],
                      );
                      final range = est.displayRange(mins);

                      return AppCard(
                        outlined: true,
                        key: ValueKey('stall_${s.stallId}'),
                        onTap: () {
                          if (!canOrder) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Ordering closed. Last order: $lastOrder',
                                ),
                              ),
                            );
                            return;
                          }
                          Navigator.pushNamed(
                            context,
                            AppRoutes.stallMenu,
                            arguments: RouteArgsStallMenu(stallId: s.stallId),
                          ).then((_) => _refresh());
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    s.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                if (s.halalApproved == true) ...[
                                  BadgePill(
                                    text: 'Halal',
                                    icon: Icons.verified,
                                    bg: Colors.green.withValues(alpha: 0.16),
                                    fg: Colors.green.shade900,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                BadgePill(
                                  text: canOrder ? 'Open' : 'Closed',
                                  icon: canOrder
                                      ? Icons.check_circle
                                      : Icons.cancel,
                                  bg: canOrder
                                      ? Colors.green.withValues(alpha: 0.18)
                                      : Colors.red.withValues(alpha: 0.18),
                                  fg: canOrder
                                      ? Colors.green.shade900
                                      : Colors.red.shade900,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.location,
                              style: const TextStyle(color: Colors.black54),
                            ),
                            const SizedBox(height: 10),

                            // Key fix: keep the right side width stable on every card
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(Icons.timer, size: 18),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Est wait: ${range.minMins}-${range.maxMins} mins',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),

                                // This makes "Quick" line up with the chevron below,
                                // even when Quick is absent.
                                SizedBox(
                                  width: 96, // fixed lane for Quick / chevron
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: range.maxMins <= 15
                                        ? BadgePill(
                                            text: 'Quick',
                                            icon: Icons.flash_on,
                                            bg: Colors.orange.withValues(
                                              alpha: 0.16,
                                            ),
                                            fg: Colors.orange.shade900,
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(Icons.schedule, size: 18),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Last order: $lastOrder',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),

                                // Same lane width as above so everything aligns.
                                const SizedBox(
                                  width: 96,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Icon(Icons.chevron_right),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              canOrder ? 'View menu' : 'Ordering unavailable',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: canOrder
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.black45,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                  const SizedBox(height: 14),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
