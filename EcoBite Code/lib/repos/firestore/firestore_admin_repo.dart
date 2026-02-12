import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreAdminRepo {
  final FirebaseFirestore db;
  FirestoreAdminRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col => db.collection('admins');

  Future<Map<String, dynamic>?> getByEmail(String email) async {
    final q = await _col.where('email', isEqualTo: email.trim()).limit(1).get();
    if (q.docs.isEmpty) return null;
    return q.docs.first.data();
  }
}
