class Stall {
  final String stallId;
  final String name;
  final String location;

  String openTime; // "09:00"
  String closeTime; // "18:00"
  bool isOpen;

  int lastOrderCutoffMins; // 30

  // Halal workflow
  bool halalApproved; // only admin should set true
  bool halalRequested; // vendor sets true to request
  String? halalRequestedBy; // vendor uid (optional)
  DateTime? halalRequestedAt; // optional
  String? halalReviewedBy; // admin uid (optional)
  DateTime? halalReviewedAt; // optional
  bool? halalRequestDeclined; // optional flag for history

  Stall({
    required this.stallId,
    required this.name,
    required this.location,
    required this.openTime,
    required this.closeTime,
    required this.isOpen,
    required this.lastOrderCutoffMins,
    required this.halalApproved,
    required this.halalRequested,
    this.halalRequestedBy,
    this.halalRequestedAt,
    this.halalReviewedBy,
    this.halalReviewedAt,
    this.halalRequestDeclined,
  });

  bool get isHalalCertified => halalApproved == true;

  Map<String, dynamic> toMap() {
    return {
      'stallId': stallId,
      'name': name,
      'location': location,
      'openTime': openTime,
      'closeTime': closeTime,
      'isOpen': isOpen,
      'lastOrderCutoffMins': lastOrderCutoffMins,

      'halalApproved': halalApproved,
      'halalRequested': halalRequested,
      'halalRequestedBy': halalRequestedBy,
      'halalRequestedAt': halalRequestedAt,
      'halalReviewedBy': halalReviewedBy,
      'halalReviewedAt': halalReviewedAt,
      'halalRequestDeclined': halalRequestDeclined,
    };
  }

  static Stall fromMap(Map<String, dynamic> m) {
    DateTime? dt(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v;
      // Firestore Timestamp has toDate()
      try {
        return (v as dynamic).toDate() as DateTime;
      } catch (_) {
        return null;
      }
    }

    return Stall(
      stallId: (m['stallId'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      location: (m['location'] ?? '') as String,
      openTime: (m['openTime'] ?? '09:00') as String,
      closeTime: (m['closeTime'] ?? '18:00') as String,
      isOpen: (m['isOpen'] ?? true) as bool,
      lastOrderCutoffMins: (m['lastOrderCutoffMins'] ?? 30) as int,

      halalApproved: (m['halalApproved'] ?? false) as bool,
      halalRequested: (m['halalRequested'] ?? false) as bool,
      halalRequestedBy: m['halalRequestedBy'] as String?,
      halalRequestedAt: dt(m['halalRequestedAt']),
      halalReviewedBy: m['halalReviewedBy'] as String?,
      halalReviewedAt: dt(m['halalReviewedAt']),
      halalRequestDeclined: m['halalRequestDeclined'] as bool?,
    );
  }
}
