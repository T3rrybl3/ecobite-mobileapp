import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_serialisers.dart';

class Vendor {
  final String uid;
  final String name;
  final String email;

  final String password; // plain text prototype
  final String stallId;

  final DateTime createdAt;

  Vendor({
    required this.uid,
    required this.name,
    required this.email,
    required this.password,
    required this.stallId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'password': password,
      'stallId': stallId,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  static Vendor fromMap(Map<String, dynamic> m) {
    return Vendor(
      uid: (m['uid'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      email: (m['email'] ?? '') as String,
      password: (m['password'] ?? '') as String,
      stallId: (m['stallId'] ?? '') as String,
      createdAt: dtFrom(m['createdAt']) ?? DateTime.now(),
    );
  }
}
