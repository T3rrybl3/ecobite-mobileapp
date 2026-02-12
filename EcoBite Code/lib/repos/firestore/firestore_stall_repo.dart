import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/stall.dart';
import '../../models/menu_item.dart';

class FirestoreStallRepo {
  final FirebaseFirestore db;
  FirestoreStallRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _stalls =>
      db.collection('stalls');

  Future<List<Stall>> allStalls() async {
    final q = await _stalls.get();
    return q.docs.map((d) => Stall.fromMap(d.data())).toList();
  }

  Future<Stall?> getStall(String stallId) async {
    final doc = await _stalls.doc(stallId).get();
    if (!doc.exists) return null;
    return Stall.fromMap(doc.data()!);
  }

  Future<List<MenuItem>> menuForStall(String stallId) async {
    final q = await _stalls.doc(stallId).collection('menuItems').get();
    return q.docs.map((d) => MenuItem.fromMap(d.data())).toList();
  }

  Future<void> updateStall(Stall s) async {
    await _stalls.doc(s.stallId).update(s.toMap());
  }

  // NEW: menu CRUD
  Future<void> upsertMenuItem(String stallId, MenuItem item) async {
    await _stalls
        .doc(stallId)
        .collection('menuItems')
        .doc(item.itemId)
        .set(item.toMap());
  }

  Future<void> deleteMenuItem(String stallId, String itemId) async {
    await _stalls.doc(stallId).collection('menuItems').doc(itemId).delete();
  }

  Future<MenuItem?> getMenuItem(String stallId, String itemId) async {
    final doc = await _stalls
        .doc(stallId)
        .collection('menuItems')
        .doc(itemId)
        .get();
    if (!doc.exists) return null;
    return MenuItem.fromMap(doc.data()!);
  }

  Future<List<Stall>> pendingHalalRequests() async {
    final q = await _stalls
        .where('halalRequested', isEqualTo: true)
        .where('halalApproved', isEqualTo: false)
        .get();
    return q.docs.map((d) => Stall.fromMap(d.data())).toList();
  }

  Future<void> requestHalal({
    required String stallId,
    required String vendorId,
  }) async {
    await _stalls.doc(stallId).update({
      'halalRequested': true,
      'halalApproved': false,
      'halalRequestedBy': vendorId,
      'halalRequestedAt': FieldValue.serverTimestamp(),
      'halalRequestDeclined': false,
    });
  }

  Future<void> approveHalal({
    required String stallId,
    required String adminId,
  }) async {
    await _stalls.doc(stallId).update({
      'halalApproved': true,
      'halalRequested': false,
      'halalReviewedBy': adminId,
      'halalReviewedAt': FieldValue.serverTimestamp(),
      'halalRequestDeclined': false,
    });
  }

  Future<void> declineHalal({
    required String stallId,
    required String adminId,
  }) async {
    await _stalls.doc(stallId).update({
      'halalApproved': false,
      'halalRequested': false,
      'halalReviewedBy': adminId,
      'halalReviewedAt': FieldValue.serverTimestamp(),
      'halalRequestDeclined': true,
    });
  }
}
