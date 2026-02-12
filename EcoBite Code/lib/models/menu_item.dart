import 'package:cloud_firestore/cloud_firestore.dart';

class MenuItem {
  final String itemId;
  final String stallId;

  final String name;
  final double price;

  final int prepMins;
  final bool isAvailable;

  // Surplus
  final bool isSurplusEnabled;
  final double? surplusPrice;
  final String? surplusStartTime;

  // remember last vendor manual change
  final DateTime? surplusManualUpdatedAt;

  // Vegetarian + preference options
  final bool isVegetarian;
  final List<String> preferenceOptions;

  // Image fields
  final String? imageUrl; // Storage download URL
  final String? imagePath; // Storage path, for delete/replace
  final String imageSource; // "none" | "upload" | "ai"
  final String imageStatus; // "none" | "generating" | "ready" | "failed"

  // NEW: saved AI prompt per item
  final String? aiPrompt;

  MenuItem({
    required this.itemId,
    required this.stallId,
    required this.name,
    required this.price,
    required this.prepMins,
    required this.isAvailable,
    required this.isSurplusEnabled,
    required this.surplusPrice,
    required this.surplusStartTime,
    required this.surplusManualUpdatedAt,
    this.isVegetarian = false,
    this.preferenceOptions = const [],

    this.imageUrl,
    this.imagePath,
    this.imageSource = "none",
    this.imageStatus = "none",

    this.aiPrompt,
  });

  Map<String, dynamic> toMap() {
    return {
      'itemId': itemId,
      'stallId': stallId,
      'name': name,
      'price': price,
      'prepMins': prepMins,
      'isAvailable': isAvailable,

      'isSurplusEnabled': isSurplusEnabled,
      'surplusPrice': surplusPrice,
      'surplusStartTime': surplusStartTime,
      'surplusManualUpdatedAt': surplusManualUpdatedAt == null
          ? null
          : Timestamp.fromDate(surplusManualUpdatedAt!),

      'isVegetarian': isVegetarian,
      'preferenceOptions': preferenceOptions,

      'imageUrl': imageUrl,
      'imagePath': imagePath,
      'imageSource': imageSource,
      'imageStatus': imageStatus,

      // NEW
      'aiPrompt': aiPrompt,
    };
  }

  static MenuItem fromMap(Map<String, dynamic> m) {
    DateTime? dt(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v;
      try {
        return (v as dynamic).toDate() as DateTime;
      } catch (_) {
        return null;
      }
    }

    final rawPrefs = (m['preferenceOptions'] ?? []) as List;
    final prefs = rawPrefs.map((e) => e.toString()).toList();

    return MenuItem(
      itemId: (m['itemId'] ?? '') as String,
      stallId: (m['stallId'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      price: (m['price'] ?? 0).toDouble(),
      prepMins: (m['prepMins'] ?? 5) as int,
      isAvailable: (m['isAvailable'] ?? true) as bool,

      isSurplusEnabled: (m['isSurplusEnabled'] ?? false) as bool,
      surplusPrice: (m['surplusPrice'] == null)
          ? null
          : (m['surplusPrice'] as num).toDouble(),
      surplusStartTime: (m['surplusStartTime'] as String?),
      surplusManualUpdatedAt: dt(m['surplusManualUpdatedAt']),

      isVegetarian: (m['isVegetarian'] ?? false) as bool,
      preferenceOptions: prefs,

      imageUrl: m['imageUrl'] as String?,
      imagePath: m['imagePath'] as String?,
      imageSource: (m['imageSource'] ?? "none") as String,
      imageStatus: (m['imageStatus'] ?? "none") as String,

      // NEW
      aiPrompt: m['aiPrompt'] as String?,
    );
  }

  static const _unset = Object();

  MenuItem copyWith({
    String? name,
    double? price,
    int? prepMins,
    bool? isAvailable,
    bool? isSurplusEnabled,
    Object? surplusPrice = _unset, // double?
    Object? surplusStartTime = _unset, // String?
    Object? surplusManualUpdatedAt = _unset, // DateTime?
    bool? isVegetarian,
    List<String>? preferenceOptions,

    Object? imageUrl = _unset, // String?
    Object? imagePath = _unset, // String?
    String? imageSource,
    String? imageStatus,

    Object? aiPrompt = _unset, // String?
  }) {
    return MenuItem(
      itemId: itemId,
      stallId: stallId,
      name: name ?? this.name,
      price: price ?? this.price,
      prepMins: prepMins ?? this.prepMins,
      isAvailable: isAvailable ?? this.isAvailable,

      isSurplusEnabled: isSurplusEnabled ?? this.isSurplusEnabled,
      surplusPrice: surplusPrice == _unset
          ? this.surplusPrice
          : surplusPrice as double?,
      surplusStartTime: surplusStartTime == _unset
          ? this.surplusStartTime
          : surplusStartTime as String?,
      surplusManualUpdatedAt: surplusManualUpdatedAt == _unset
          ? this.surplusManualUpdatedAt
          : surplusManualUpdatedAt as DateTime?,

      isVegetarian: isVegetarian ?? this.isVegetarian,
      preferenceOptions: preferenceOptions ?? this.preferenceOptions,

      imageUrl: imageUrl == _unset ? this.imageUrl : imageUrl as String?,
      imagePath: imagePath == _unset ? this.imagePath : imagePath as String?,
      imageSource: imageSource ?? this.imageSource,
      imageStatus: imageStatus ?? this.imageStatus,

      aiPrompt: aiPrompt == _unset ? this.aiPrompt : aiPrompt as String?,
    );
  }
}
