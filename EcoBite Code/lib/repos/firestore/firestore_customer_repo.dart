import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/customer.dart';

class FirestoreCustomerRepo {
  final FirebaseFirestore db;
  FirestoreCustomerRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      db.collection('customers');

  Future<Customer?> getById(String uid) async {
    final doc = await _col.doc(uid).get();
    if (!doc.exists) return null;
    return Customer.fromMap(doc.data()!);
  }

  Future<Customer?> getByEmail(String email) async {
    final q = await _col.where('email', isEqualTo: email.trim()).limit(1).get();
    if (q.docs.isEmpty) return null;
    return Customer.fromMap(q.docs.first.data());
  }

  Future<void> insert(Customer c) async {
    await _col.doc(c.uid).set(c.toMap());
  }

  Future<void> update(Customer c) async {
    await _col.doc(c.uid).update(c.toMap());
  }
}
