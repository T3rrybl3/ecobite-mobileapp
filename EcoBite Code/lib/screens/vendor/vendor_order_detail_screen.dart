import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_scaffold.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../repos/firestore/firestore_order_repo.dart';
import '../../services_fs/vendor_service_fs.dart';
import '../../models/order.dart';

class VendorOrderDetailScreen extends StatelessWidget {
  final String orderId;
  const VendorOrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<FirestoreOrderRepo>();
    final vendorService = context.read<VendorServiceFS>();

    return AppScaffold(
      title: 'Order Detail',
      child: FutureBuilder(
        future: repo.getById(orderId),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final o = snap.data;
          if (o == null) {
            return const EmptyState(
              icon: Icons.receipt_long,
              title: 'Order not found',
              subtitle: 'This order may have been removed.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusChip(status: o.status),
                        const SizedBox(width: 8),
                        if (o.isFastQueue)
                          const Chip(label: Text('Fast Queue')),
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
                    const SizedBox(height: 12),
                    const Text(
                      'Items',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...o.items.map((it) {
                      final prefs = it.selectedPrefs;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('- ${it.name} x${it.quantity}'),
                            if (prefs.isNotEmpty)
                              Text(
                                'Prefs: ${prefs.join(", ")}',
                                style: const TextStyle(color: Colors.black54),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SectionHeader(title: 'Actions'),
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: o.status == OrderStatus.queued
                            ? () async {
                                await vendorService.startPreparing(o.orderId);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Marked as Preparing.'),
                                  ),
                                );
                                Navigator.pop(context);
                              }
                            : null,
                        icon: const Icon(Icons.local_fire_department),
                        label: const Text('Start preparing'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: o.status == OrderStatus.preparing
                            ? () async {
                                await vendorService.markReady(o.orderId);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Marked as Ready.'),
                                  ),
                                );
                                Navigator.pop(context);
                              }
                            : null,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Mark ready'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}
