import '../models/customer.dart';
import '../models/vendor.dart';
import '../state/session_state.dart';
import '../repos/firestore/firestore_customer_repo.dart';
import '../repos/firestore/firestore_vendor_repo.dart';
import '../repos/firestore/firestore_admin_repo.dart';

class AuthServiceFS {
  final SessionState session;
  final FirestoreCustomerRepo customers;
  final FirestoreVendorRepo vendors;
  final FirestoreAdminRepo admins;

  AuthServiceFS({
    required this.session,
    required this.customers,
    required this.vendors,
    required this.admins,
  });
  Future<String?> loginAdmin(String email, String password) async {
    final a = await admins.getByEmail(email);
    if (a == null) return 'Account not found';
    if ((a['password'] ?? '') != password) return 'Incorrect password';
    final uid = (a['uid'] ?? 'admin_001') as String;
    session.setAdmin(uid);
    return null;
  }

  Future<String?> loginCustomer(String email, String password) async {
    final c = await customers.getByEmail(email);
    if (c == null) return 'Account not found';
    if (c.password != password) return 'Incorrect password';
    session.setCustomer(c.uid);
    return null;
  }

  Future<String?> loginVendor(String email, String password) async {
    final v = await vendors.getByEmail(email);
    if (v == null) return 'Account not found';
    if (v.password != password) return 'Incorrect password';
    session.setVendor(v.uid);
    return null;
  }

  Future<String?> signUpCustomer({
    required String name,
    required String email,
    required String password,
  }) async {
    final existing = await customers.getByEmail(email);
    if (existing != null) return 'Email already registered';

    final uid = 'cust_${DateTime.now().millisecondsSinceEpoch}';
    final c = Customer(
      uid: uid,
      name: name.trim(),
      email: email.trim(),
      password: password,
      isPremium: false,
      premiumUntil: null,

      trialUsed: false,
      firstPurchaseDiscountUsed: false,

      createdAt: DateTime.now(),
    );

    await customers.insert(c);
    session.setCustomer(uid);
    return null;
  }

  void logout() => session.logout();

  Future<Customer?> currentCustomer() async {
    if (session.role != SessionRole.customer || session.uid == null)
      return null;
    return customers.getById(session.uid!);
  }

  Future<Vendor?> currentVendor() async {
    if (session.role != SessionRole.vendor || session.uid == null) return null;
    return vendors.getById(session.uid!);
  }
}
