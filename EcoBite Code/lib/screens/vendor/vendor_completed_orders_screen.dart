import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../models/order.dart';
import '../../services_fs/vendor_service_fs.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';

class VendorCompletedOrdersTab extends StatelessWidget {
  final String stallId;
  const VendorCompletedOrdersTab({super.key, required this.stallId});

  @override
  Widget build(BuildContext context) {
    final vendorService = context.read<VendorServiceFS>();

    return FutureBuilder<List<Order>>(
      future: vendorService.stallCompletedOrders(stallId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final orders = snap.data!;
        if (orders.isEmpty) {
          return const EmptyState(
            icon: Icons.history,
            title: 'No completed orders',
            subtitle: 'Collected and cancelled orders will appear here.',
          );
        }

        orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        return ListView(
          padding: const EdgeInsets.all(12),
          children: orders.map((o) {
            return AppCard(
              outlined: true,
              onTap: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.vendorOrderDetail,
                  arguments: RouteArgsVendorOrderDetail(orderId: o.orderId),
                );
              },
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
                  Text(
                    o.status == OrderStatus.collected ? 'Collected'
                        : (o.cancelMessage ?? 'Cancelled'),
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
