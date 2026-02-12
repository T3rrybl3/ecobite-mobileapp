import 'package:flutter/material.dart';
import '../models/order.dart';
import 'badge_pill.dart';

class StatusChip extends StatelessWidget {
  final OrderStatus status;
  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case OrderStatus.queued:
        return const BadgePill(text: 'Queued', icon: Icons.schedule);
      case OrderStatus.preparing:
        return const BadgePill(
          text: 'Preparing',
          icon: Icons.local_fire_department,
        );
      case OrderStatus.ready:
        return const BadgePill(text: 'Ready', icon: Icons.check_circle);
      case OrderStatus.collected:
        return const BadgePill(text: 'Collected', icon: Icons.done_all);
      case OrderStatus.cancelled:
        return BadgePill(
          text: 'Cancelled',
          icon: Icons.cancel,
          bg: Theme.of(context).colorScheme.errorContainer,
          fg: Theme.of(context).colorScheme.onErrorContainer,
        );
    }
  }
}
