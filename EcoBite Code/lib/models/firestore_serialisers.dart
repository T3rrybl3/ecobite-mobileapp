import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? dtFrom(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}

Timestamp? tsFromDateTime(DateTime? dt) {
  if (dt == null) return null;
  return Timestamp.fromDate(dt);
}
