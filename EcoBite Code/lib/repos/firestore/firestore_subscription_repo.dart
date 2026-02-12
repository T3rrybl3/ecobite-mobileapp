import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreSubscriptionRepo {
  final FirebaseFirestore db;
  FirestoreSubscriptionRepo({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      db.collection('subscriptionTransactions');

  Future<void> addTx({
    required String customerId,
    required double amount,
    required int durationDays,
    required String reason, // NEW
    Map<String, dynamic>? meta, // NEW
  }) async {
    final txId = 'tx_${DateTime.now().millisecondsSinceEpoch}';
    await _col.doc(txId).set({
      'txId': txId,
      'customerId': customerId,
      'amount': amount,
      'durationDays': durationDays,
      'reason': reason,
      'meta': meta ?? {},
      'createdAt': Timestamp.now(),
    });
  }

  Future<double> totalRevenue() async {
    final q = await _col.get();
    double sum = 0;
    for (final d in q.docs) {
      sum += (d.data()['amount'] ?? 0).toDouble();
    }
    return sum;
  }

  /// NEW: fetch recent transactions (newest first)
  Future<List<Map<String, dynamic>>> recentTx({int limit = 200}) async {
    final q = await _col
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return q.docs.map((d) => d.data()).toList();
  }

  /// NEW: totals by reason
  Future<Map<String, double>> totalsByReason() async {
    final q = await _col.get();
    final map = <String, double>{};
    for (final d in q.docs) {
      final data = d.data();
      final reason = (data['reason'] ?? 'unknown').toString();
      final amt = (data['amount'] ?? 0).toDouble();
      map[reason] = (map[reason] ?? 0) + amt;
    }
    return map;
  }
}
