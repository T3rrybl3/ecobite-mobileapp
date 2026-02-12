import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/order.dart' as model;

class FirestoreOrderRepo {
  final FirebaseFirestore db;
  FirestoreOrderRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col => db.collection('orders');

  Future<void> insert(model.Order o) async {
    await _col.doc(o.orderId).set(o.toMap());
  }

  Future<void> update(model.Order o) async {
    await _col.doc(o.orderId).update(o.toMap());
  }

  Future<model.Order?> getById(String orderId) async {
    final doc = await _col.doc(orderId).get();
    if (!doc.exists) return null;
    return model.Order.fromMap(doc.data()!);
  }

  Future<List<model.Order>> ordersByCustomer(String customerId) async {
    final q = await _col.where('customerId', isEqualTo: customerId).get();
    final list = q.docs.map((d) => model.Order.fromMap(d.data())).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<List<model.Order>> ordersByStall(String stallId) async {
    final q = await _col.where('stallId', isEqualTo: stallId).get();
    return q.docs.map((d) => model.Order.fromMap(d.data())).toList();
  }

  Future<model.Order?> findReadyOrderByCodeForStall({
    required String stallId,
    required String pickupCode,
  }) async {
    final q = await _col
        .where('stallId', isEqualTo: stallId)
        .where('pickupCode', isEqualTo: pickupCode)
        .limit(1)
        .get();

    if (q.docs.isEmpty) return null;

    final o = model.Order.fromMap(q.docs.first.data());
    if (o.status != model.OrderStatus.ready) return null;
    if (o.pickupCodeUsed) return null;

    return o;
  }

  // NEW: active orders for vendor dashboard
  Future<List<model.Order>> activeOrdersByStall(String stallId) async {
    final list = await ordersByStall(stallId);
    return list
        .where(
          (o) =>
              o.status == model.OrderStatus.queued ||
              o.status == model.OrderStatus.preparing ||
              o.status == model.OrderStatus.ready,
        )
        .toList();
  }

  // NEW: completed orders (history) for vendor
  Future<List<model.Order>> completedOrdersByStall(String stallId) async {
    final list = await ordersByStall(stallId);
    final hist = list
        .where(
          (o) =>
              o.status == model.OrderStatus.collected ||
              o.status == model.OrderStatus.cancelled,
        )
        .toList();

    // Sort by most recent completion time, fallback createdAt
    DateTime endTime(model.Order o) =>
        o.collectedAt ?? o.cancelledAt ?? o.createdAt;

    hist.sort((a, b) => endTime(b).compareTo(endTime(a)));
    return hist;
  }
}
