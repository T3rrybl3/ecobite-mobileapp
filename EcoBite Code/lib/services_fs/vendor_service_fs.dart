import '../models/order.dart';
import '../models/vendor.dart';
import '../repos/firestore/firestore_order_repo.dart';
import '../repos/firestore/firestore_vendor_repo.dart';
import '../repos/firestore/firestore_stall_repo.dart';
import '../state/session_state.dart';

class VendorServiceFS {
  final SessionState session;
  final FirestoreOrderRepo orders;
  final FirestoreStallRepo stalls;
  final FirestoreVendorRepo vendors;

  VendorServiceFS({
    required this.session,
    required this.orders,
    required this.stalls,
    required this.vendors,
  });

  Future<Vendor?> currentVendor() async {
    if (session.role != SessionRole.vendor || session.uid == null) return null;
    return vendors.getById(session.uid!);
  }

  Future<String?> currentStallId() async {
    final v = await currentVendor();
    return v?.stallId;
  }

  Future<List<Order>> stallActiveOrdersSorted(String stallId) async {
    final list = await orders.activeOrdersByStall(stallId);

    int rankStatus(OrderStatus s) {
      switch (s) {
        case OrderStatus.queued:
          return 0;
        case OrderStatus.preparing:
          return 1;
        case OrderStatus.ready:
          return 2;
        case OrderStatus.collected:
          return 3;
        case OrderStatus.cancelled:
          return 3;
      }
    }

    list.sort((a, b) {
      final rs = rankStatus(a.status).compareTo(rankStatus(b.status));
      if (rs != 0) return rs;

      // For queued: Fast Queue first, then earliest first
      if (a.status == OrderStatus.queued && b.status == OrderStatus.queued) {
        if (a.isFastQueue != b.isFastQueue) {
          return a.isFastQueue ? -1 : 1;
        }
        return a.createdAt.compareTo(b.createdAt);
      }

      // For preparing: earliest started first
      if (a.status == OrderStatus.preparing &&
          b.status == OrderStatus.preparing) {
        final at = a.startedAt ?? a.createdAt;
        final bt = b.startedAt ?? b.createdAt;
        return at.compareTo(bt);
      }

      // For ready: earliest ready first
      if (a.status == OrderStatus.ready && b.status == OrderStatus.ready) {
        final at = a.readyAt ?? a.createdAt;
        final bt = b.readyAt ?? b.createdAt;
        return at.compareTo(bt);
      }

      return a.createdAt.compareTo(b.createdAt);
    });

    return list;
  }

  Future<List<Order>> stallCompletedOrders(String stallId) async {
    return orders.completedOrdersByStall(stallId);
  }

  Future<void> startPreparing(String orderId) async {
    final o = await orders.getById(orderId);
    if (o == null) return;
    if (o.status != OrderStatus.queued) return;

    o.status = OrderStatus.preparing;
    o.startedAt = DateTime.now();
    await orders.update(o);
  }

  Future<void> markReady(String orderId) async {
    final o = await orders.getById(orderId);
    if (o == null) return;
    if (o.status != OrderStatus.preparing) return;

    o.status = OrderStatus.ready;
    o.readyAt = DateTime.now();
    await orders.update(o);
  }

  Future<Order?> findReadyOrderByCodeForStall({
    required String stallId,
    required String pickupCode,
  }) async {
    return orders.findReadyOrderByCodeForStall(
      stallId: stallId,
      pickupCode: pickupCode,
    );
  }

  Future<String?> confirmCollection(String orderId) async {
    final o = await orders.getById(orderId);
    if (o == null) return 'Order not found';
    if (o.status != OrderStatus.ready) return 'Order is not ready';
    if (o.pickupCodeUsed) return 'Code already used';

    o.pickupCodeUsed = true;
    o.status = OrderStatus.collected;
    o.collectedAt = DateTime.now();
    await orders.update(o);
    return null;
  }

  Future<String?> cancelOrder(String orderId) async {
    final o = await orders.getById(orderId);
    if (o == null) return 'Order not found';
    if (o.status == OrderStatus.collected)
      return 'Cannot cancel a collected order';
    if (o.status == OrderStatus.cancelled) return 'Order already cancelled';

    final v = await currentVendor();
    final vendorId = v?.uid ?? 'vendor';

    o.status = OrderStatus.cancelled;
    o.cancelledAt = DateTime.now();
    o.cancelledBy = vendorId;
    o.cancelMessage = 'Cancelled by stall, refund processed';
    await orders.update(o);

    return null;
  }

  Future<void> updateOperatingHours({
    required String stallId,
    required String openTime,
    required String closeTime,
    required bool isOpen,
  }) async {
    final s = await stalls.getStall(stallId);
    if (s == null) return;
    s.openTime = openTime;
    s.closeTime = closeTime;
    s.isOpen = isOpen;
    await stalls.updateStall(s);
  }

  Future<void> setHalalRequest({
    required String stallId,
    required bool requested,
  }) async {
    final s = await stalls.getStall(stallId);
    if (s == null) return;

    s.halalRequested = requested;

    // vendor cannot approve it
    // optional: if vendor turns request off, keep approval as-is or reset it
    // I recommend: reset approval to false when request is turned off
    if (!requested) {
      s.halalApproved = false;
    }

    await stalls.updateStall(s);
  }

  Future<void> requestHalalCertification() async {
    final v = await currentVendor();
    if (v == null) return;

    final stallId = v.stallId;

    await stalls.requestHalal(stallId: stallId, vendorId: v.uid);
  }
}
