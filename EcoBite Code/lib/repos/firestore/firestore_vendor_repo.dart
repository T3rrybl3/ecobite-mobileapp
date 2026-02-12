import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/vendor.dart';

class FirestoreVendorRepo {
  final FirebaseFirestore db;
  FirestoreVendorRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      db.collection('vendors');

  Future<Vendor?> getById(String uid) async {
    final doc = await _col.doc(uid).get();
    if (!doc.exists) return null;
    return Vendor.fromMap(doc.data()!);
  }

  Future<Vendor?> getByEmail(String email) async {
    final q = await _col.where('email', isEqualTo: email.trim()).limit(1).get();
    if (q.docs.isEmpty) return null;
    return Vendor.fromMap(q.docs.first.data());
  }

  Future<void> insert(Vendor v) async {
    await _col.doc(v.uid).set(v.toMap());
  }

  Future<void> update(Vendor v) async {
    await _col.doc(v.uid).update(v.toMap());
  }
}
