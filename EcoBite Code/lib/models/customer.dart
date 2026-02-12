import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_serialisers.dart';

class Customer {
  final String uid;
  final String name;
  final String email;

  final String password; // plain text prototype

  bool isPremium;
  DateTime? premiumUntil;

  // NEW FLAGS
  bool trialUsed; // free trial has been claimed before
  bool firstPurchaseDiscountUsed; // 5% off has been used before

  final DateTime createdAt;

  Customer({
    required this.uid,
    required this.name,
    required this.email,
    required this.password,
    required this.isPremium,
    required this.premiumUntil,
    required this.trialUsed,
    required this.firstPurchaseDiscountUsed,
    required this.createdAt,
  });

  bool get premiumActive {
    final until = premiumUntil;
    if (!isPremium || until == null) return false;
    return DateTime.now().isBefore(until);
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'password': password,
      'isPremium': isPremium,
      'premiumUntil': tsFromDateTime(premiumUntil),

      // NEW
      'trialUsed': trialUsed,
      'firstPurchaseDiscountUsed': firstPurchaseDiscountUsed,

      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  static Customer fromMap(Map<String, dynamic> m) {
    return Customer(
      uid: (m['uid'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      email: (m['email'] ?? '') as String,
      password: (m['password'] ?? '') as String,
      isPremium: (m['isPremium'] ?? false) as bool,
      premiumUntil: dtFrom(m['premiumUntil']),

      // NEW (defaults for old docs)
      trialUsed: (m['trialUsed'] ?? false) as bool,
      firstPurchaseDiscountUsed:
          (m['firstPurchaseDiscountUsed'] ?? false) as bool,

      createdAt: dtFrom(m['createdAt']) ?? DateTime.now(),
    );
  }
}
