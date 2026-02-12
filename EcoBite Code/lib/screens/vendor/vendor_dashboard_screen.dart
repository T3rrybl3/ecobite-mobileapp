import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/order.dart';
import '../../services_fs/vendor_service_fs.dart';
import '../../widgets/app_card.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/confirm_dialog.dart';

class VendorDashboardTab extends StatefulWidget {
  const VendorDashboardTab({super.key});

  @override
  State<VendorDashboardTab> createState() => _VendorDashboardTabState();
}

class _VendorDashboardTabState extends State<VendorDashboardTab> {
  int _refreshTick = 0;
  void _refresh() => setState(() => _refreshTick++);

  Future<void> _cancelOrder(
    BuildContext context,
    VendorServiceFS vendorService,
    Order o,
  ) async {
    final confirm = await showDangerConfirmDialog(
      context: context,
      title: 'Cancel order...',
      message: 'This will mark the order as cancelled for the customer.',
      confirmText: 'Cancel order',
    );

    if (confirm != true) return;

    final err = await vendorService.cancelOrder(o.orderId);
    if (!context.mounted) return;

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Order cancelled')));
      _refresh();
    }
  }

  Widget _orderCard({
    required BuildContext context,
    required VendorServiceFS vendorService,
    required Order o,
    required String prefix,
    required bool startAllowed,
    String? startBlockedReason,
  }) {
    final isQueued = o.status == OrderStatus.queued;
    final isPreparing = o.status == OrderStatus.preparing;

    final cs = Theme.of(context).colorScheme;

    const trailingW = 40.0; // keeps menu aligned across cards
    const trailingH = 28.0;

    return AppCard(
      outlined: true,
      onTap: () {
        Navigator.pushNamed(
          context,
          AppRoutes.vendorOrderDetail,
          arguments: RouteArgsVendorOrderDetail(orderId: o.orderId),
        ).then((_) => _refresh());
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row with fixed trailing column so alignment is stable
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  '$prefix ${o.orderId}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              SizedBox(
                width: trailingW,
                height: trailingH,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PopupMenuButton<String>(
                    tooltip: 'Order actions',
                    onSelected: (v) {
                      if (v == 'cancel') {
                        _cancelOrder(context, vendorService, o);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'cancel',
                        child: Text('Cancel order'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Status + Fast Queue aligned
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              StatusChip(status: o.status),
              const SizedBox(width: 8),
              if (o.isFastQueue)
                const BadgePill(
                  text: 'Fast Queue',
                  icon: Icons.workspace_premium,
                ),
              const Spacer(),
              // Reserve the same trailing column width for consistent right edge
              const SizedBox(width: trailingW, height: trailingH),
            ],
          ),

          if (isQueued && !o.isFastQueue && !startAllowed) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.errorContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.error.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info,
                    color: cs.error.withValues(alpha: 0.9),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      startBlockedReason ??
                          'Start is locked until Fast Queue is cleared.',
                      style: TextStyle(
                        color: cs.error.withValues(alpha: 0.95),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),

          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.timer,
                size: 18,
                color: cs.onSurface.withValues(alpha: 0.60),
              ),
              const SizedBox(width: 6),
              Text(
                'Work: ${o.workMins} mins',
                style: TextStyle(color: cs.onSurface.withValues(alpha: 0.60)),
              ),
              const Spacer(),
              const SizedBox(width: trailingW, height: trailingH),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isQueued
                      ? (startAllowed
                            ? () async {
                                await vendorService.startPreparing(o.orderId);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Marked as Preparing'),
                                  ),
                                );
                                _refresh();
                              }
                            : () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      startBlockedReason ??
                                          'Finish Fast Queue orders first.',
                                    ),
                                  ),
                                );
                              })
                      : null,
                  icon: const Icon(Icons.local_fire_department),
                  label: const Text('Start'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isPreparing
                      ? () async {
                          await vendorService.markReady(o.orderId);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Marked as Ready')),
                          );
                          _refresh();
                        }
                      : null,
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Ready'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendorService = context.read<VendorServiceFS>();

    return FutureBuilder<String?>(
      key: ValueKey('stall_${_refreshTick}'),
      future: vendorService.currentStallId(),
      builder: (context, stallSnap) {
        if (!stallSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final stallId = stallSnap.data;
        if (stallId == null) {
          return const EmptyState(
            icon: Icons.lock,
            title: 'Not logged in',
            subtitle: 'Please log in as a vendor.',
          );
        }

        return FutureBuilder<List<Order>>(
          key: ValueKey('orders_${stallId}_$_refreshTick'),
          future: vendorService.stallActiveOrdersSorted(stallId),
          builder: (context, oSnap) {
            if (!oSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final orders = oSnap.data!;
            if (orders.isEmpty) {
              return const EmptyState(
                icon: Icons.inbox,
                title: 'No active orders',
                subtitle: 'New orders will appear here.',
              );
            }

            final queuedFast = orders
                .where((o) => o.status == OrderStatus.queued && o.isFastQueue)
                .toList();
            final hasFastQueued = queuedFast.isNotEmpty;
            const blockMsg =
                'Fast Queue exists. Complete it before starting Normal Queue.';

            final queuedNormal = orders
                .where((o) => o.status == OrderStatus.queued && !o.isFastQueue)
                .toList();
            final preparing = orders
                .where((o) => o.status == OrderStatus.preparing)
                .toList();
            final ready = orders
                .where((o) => o.status == OrderStatus.ready)
                .toList();

            final children = <Widget>[];

            if (queuedFast.isNotEmpty) {
              children.add(const SectionHeader(title: 'Fast Queue, do first'));
              for (int i = 0; i < queuedFast.length; i++) {
                children.add(
                  _orderCard(
                    context: context,
                    vendorService: vendorService,
                    o: queuedFast[i],
                    prefix: '#${i + 1}',
                    startAllowed: true,
                  ),
                );
              }
            }

            if (queuedNormal.isNotEmpty) {
              children.add(const SectionHeader(title: 'Normal Queue'));
              for (int i = 0; i < queuedNormal.length; i++) {
                children.add(
                  _orderCard(
                    context: context,
                    vendorService: vendorService,
                    o: queuedNormal[i],
                    prefix: '#${i + 1}',
                    startAllowed: !hasFastQueued,
                    startBlockedReason: blockMsg,
                  ),
                );
              }
            }

            if (preparing.isNotEmpty) {
              children.add(const SectionHeader(title: 'Preparing'));
              for (int i = 0; i < preparing.length; i++) {
                children.add(
                  _orderCard(
                    context: context,
                    vendorService: vendorService,
                    o: preparing[i],
                    prefix: '-',
                    startAllowed: true,
                  ),
                );
              }
            }

            if (ready.isNotEmpty) {
              children.add(const SectionHeader(title: 'Ready for collection'));
              for (int i = 0; i < ready.length; i++) {
                children.add(
                  _orderCard(
                    context: context,
                    vendorService: vendorService,
                    o: ready[i],
                    prefix: '-',
                    startAllowed: true,
                  ),
                );
              }
            }

            children.add(const SizedBox(height: 12));
            return ListView(
              padding: const EdgeInsets.all(12),
              children: children,
            );
          },
        );
      },
    );
  }
}
