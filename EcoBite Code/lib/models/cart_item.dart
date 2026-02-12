class CartItem {
  final String itemId;
  final String stallId;

  final String name;
  final double price;
  final int prepMins;

  int quantity;

  // customer-selected preferences for this cart line
  List<String> selectedPrefs;

  CartItem({
    required this.itemId,
    required this.stallId,
    required this.name,
    required this.price,
    required this.prepMins,
    required this.quantity,
    List<String>? selectedPrefs,
  }) : selectedPrefs = selectedPrefs ?? <String>[];

  int get workMins => quantity * prepMins;
}
