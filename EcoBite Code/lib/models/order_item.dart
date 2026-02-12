class OrderItem {
  final String itemId;
  final String name;
  final double price;
  final int prepMins;
  final int quantity;

  // NEW: customer-selected preferences for this item
  final List<String> selectedPrefs;

  OrderItem({
    required this.itemId,
    required this.name,
    required this.price,
    required this.prepMins,
    required this.quantity,
    this.selectedPrefs = const [],
  });

  int get workMins => quantity * prepMins;

  Map<String, dynamic> toMap() {
    return {
      'itemId': itemId,
      'name': name,
      'price': price,
      'prepMins': prepMins,
      'quantity': quantity,
      // NEW
      'selectedPrefs': selectedPrefs,
    };
  }

  static OrderItem fromMap(Map<String, dynamic> m) {
    final raw = (m['selectedPrefs'] ?? []) as List;
    final prefs = raw.map((e) => e.toString()).toList();

    return OrderItem(
      itemId: (m['itemId'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      price: (m['price'] ?? 0).toDouble(),
      prepMins: (m['prepMins'] ?? 5) as int,
      quantity: (m['quantity'] ?? 1) as int,
      // NEW
      selectedPrefs: prefs,
    );
  }
}
