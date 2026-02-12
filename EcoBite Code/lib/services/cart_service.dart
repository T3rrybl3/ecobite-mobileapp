import 'package:flutter/foundation.dart';
import '../models/cart_item.dart';
import '../models/menu_item.dart';

class CartService extends ChangeNotifier {
  final Map<String, CartItem> _items = {}; // key: stallId|itemId

  List<CartItem> get items => _items.values.toList(growable: false);

  bool get isEmpty => _items.isEmpty;

  String _key(String stallId, String itemId) => '$stallId|$itemId';

  void add(MenuItem m) {
    final key = _key(m.stallId, m.itemId);
    final existing = _items[key];

    if (existing == null) {
      _items[key] = CartItem(
        itemId: m.itemId,
        stallId: m.stallId,
        name: m.name,
        price:
            (m.surplusPrice != null &&
                m.surplusPrice! > 0 &&
                m.surplusPrice! < m.price)
            ? m.surplusPrice!
            : m.price,
        prepMins: m.prepMins,
        quantity: 1,
        selectedPrefs: const [],
      );
    } else {
      existing.quantity += 1;
    }
    notifyListeners();
  }

  void removeOne(CartItem c) {
    final key = _key(c.stallId, c.itemId);
    final existing = _items[key];
    if (existing == null) return;
    existing.quantity -= 1;
    if (existing.quantity <= 0) _items.remove(key);
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  Map<String, List<CartItem>> groupByStall() {
    final map = <String, List<CartItem>>{};
    for (final c in items) {
      map.putIfAbsent(c.stallId, () => []);
      map[c.stallId]!.add(c);
    }
    return map;
  }

  double totalPrice() {
    double sum = 0;
    for (final c in items) {
      sum += c.price * c.quantity;
    }
    return sum;
  }

  int quantityFor(String itemId, String stallId) {
    final key = _key(stallId, itemId);
    return _items[key]?.quantity ?? 0;
  }

  void removeOneById(String itemId, String stallId) {
    final key = _key(stallId, itemId);
    final existing = _items[key];
    if (existing == null) return;
    existing.quantity -= 1;
    if (existing.quantity <= 0) _items.remove(key);
    notifyListeners();
  }

  int totalQty() {
    int sum = 0;
    for (final c in items) {
      sum += c.quantity;
    }
    return sum;
  }

  // -------------------------------
  // NEW: preferences APIs
  // -------------------------------

  List<String> prefsFor(String itemId, String stallId) {
    final key = _key(stallId, itemId);
    return List<String>.from(_items[key]?.selectedPrefs ?? const []);
  }

  void setPrefsFor(String itemId, String stallId, List<String> prefs) {
    final key = _key(stallId, itemId);
    final existing = _items[key];
    if (existing == null) return;
    existing.selectedPrefs = List<String>.from(prefs);
    notifyListeners();
  }

  void addWithPrefs(
    MenuItem m, {
    int qty = 1,
    List<String> selectedPrefs = const [],
  }) {
    final key = _key(m.stallId, m.itemId);
    final existing = _items[key];

    final unitPrice =
        (m.surplusPrice != null &&
            m.surplusPrice! > 0 &&
            m.surplusPrice! < m.price)
        ? m.surplusPrice!
        : m.price;

    if (existing == null) {
      _items[key] = CartItem(
        itemId: m.itemId,
        stallId: m.stallId,
        name: m.name,
        price: unitPrice,
        prepMins: m.prepMins,
        quantity: qty,
        selectedPrefs: List<String>.from(selectedPrefs),
      );
    } else {
      existing.quantity += qty;
      existing.selectedPrefs = List<String>.from(selectedPrefs);
    }

    notifyListeners();
  }
}
