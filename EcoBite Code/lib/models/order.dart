import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_serialisers.dart';
import 'order_item.dart';

enum OrderStatus { queued, preparing, ready, collected, cancelled }

class Order {
  final String orderId;
  final String customerId;
  final String stallId;

  final List<OrderItem> items;

  final int workMins;
  final bool isFastQueue;

  OrderStatus status;

  final String pickupCode;
  bool pickupCodeUsed;

  final DateTime createdAt;
  DateTime? startedAt;
  DateTime? readyAt;
  DateTime? collectedAt;

  // NEW: cancellation fields
  DateTime? cancelledAt;
  String? cancelledBy; // vendor uid (or 'system')
  String? cancelMessage; // message shown to customer

  Order({
    required this.orderId,
    required this.customerId,
    required this.stallId,
    required this.items,
    required this.workMins,
    required this.isFastQueue,
    required this.status,
    required this.pickupCode,
    required this.pickupCodeUsed,
    required this.createdAt,
    this.startedAt,
    this.readyAt,
    this.collectedAt,
    this.cancelledAt,
    this.cancelledBy,
    this.cancelMessage,
  });

  String get statusLabel {
    switch (status) {
      case OrderStatus.queued:
        return 'Queued';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
      case OrderStatus.collected:
        return 'Collected';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  static OrderStatus statusFromString(String s) {
    switch (s) {
      case 'queued':
        return OrderStatus.queued;
      case 'preparing':
        return OrderStatus.preparing;
      case 'ready':
        return OrderStatus.ready;
      case 'collected':
        return OrderStatus.collected;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.queued;
    }
  }

  static String statusToString(OrderStatus s) {
    switch (s) {
      case OrderStatus.queued:
        return 'queued';
      case OrderStatus.preparing:
        return 'preparing';
      case OrderStatus.ready:
        return 'ready';
      case OrderStatus.collected:
        return 'collected';
      case OrderStatus.cancelled:
        return 'cancelled';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'orderId': orderId,
      'customerId': customerId,
      'stallId': stallId,
      'items': items.map((e) => e.toMap()).toList(),
      'workMins': workMins,
      'isFastQueue': isFastQueue,
      'status': statusToString(status),
      'pickupCode': pickupCode,
      'pickupCodeUsed': pickupCodeUsed,
      'createdAt': Timestamp.fromDate(createdAt),
      'startedAt': tsFromDateTime(startedAt),
      'readyAt': tsFromDateTime(readyAt),
      'collectedAt': tsFromDateTime(collectedAt),

      // NEW
      'cancelledAt': tsFromDateTime(cancelledAt),
      'cancelledBy': cancelledBy,
      'cancelMessage': cancelMessage,
    };
  }

  static Order fromMap(Map<String, dynamic> m) {
    final itemsRaw = (m['items'] ?? []) as List;
    final items = itemsRaw
        .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e)))
        .toList();

    return Order(
      orderId: (m['orderId'] ?? '') as String,
      customerId: (m['customerId'] ?? '') as String,
      stallId: (m['stallId'] ?? '') as String,
      items: items,
      workMins: (m['workMins'] ?? 0) as int,
      isFastQueue: (m['isFastQueue'] ?? false) as bool,
      status: statusFromString((m['status'] ?? 'queued') as String),
      pickupCode: (m['pickupCode'] ?? '') as String,
      pickupCodeUsed: (m['pickupCodeUsed'] ?? false) as bool,
      createdAt: dtFrom(m['createdAt']) ?? DateTime.now(),
      startedAt: dtFrom(m['startedAt']),
      readyAt: dtFrom(m['readyAt']),
      collectedAt: dtFrom(m['collectedAt']),

      // NEW
      cancelledAt: dtFrom(m['cancelledAt']),
      cancelledBy: (m['cancelledBy'] as String?),
      cancelMessage: (m['cancelMessage'] as String?),
    );
  }
}
