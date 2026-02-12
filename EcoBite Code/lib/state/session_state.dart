import 'package:flutter/material.dart';

enum SessionRole { customer, vendor, admin }

class SessionState extends ChangeNotifier {
  String? uid;
  SessionRole? role;

  void setCustomer(String id) {
    uid = id;
    role = SessionRole.customer;
    notifyListeners();
  }

  void setVendor(String id) {
    uid = id;
    role = SessionRole.vendor;
    notifyListeners();
  }

  void setAdmin(String id) {
    uid = id;
    role = SessionRole.admin;
    notifyListeners();
  }

  void logout() {
    uid = null;
    role = null;
    notifyListeners();
  }
}
