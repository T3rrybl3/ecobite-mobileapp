import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/order.dart';
import '../models/order.dart' as model;
import '../models/order_item.dart';
import '../repos/firestore/firestore_order_repo.dart';
import '../repos/firestore/firestore_customer_repo.dart';
import '../repos/firestore/firestore_stall_repo.dart';
import '../services/cart_service.dart';
import '../utils/time_utils.dart';
import '../utils/surplus_utils.dart';

class OrderServiceFS {
  final FirestoreOrderRepo orders;
  final FirestoreCustomerRepo customers;
  final FirestoreStallRepo stalls;

  // logs deductions into subscriptionTransactions for admin revenue screen
  final FirebaseFirestore db;

  OrderServiceFS({
    required this.orders,
    required this.customers,
    required this.stalls,
    FirebaseFirestore? db,
  }) : db = db ?? FirebaseFirestore.instance;

  Future<List<model.Order>> customerOrders(String customerId) async {
    return orders.ordersByCustomer(customerId);
  }

  /// Validates cart against stall ordering windows.
  /// Returns error string if blocked, else null.
  Future<String?> validateCartCanPlace(CartService cart) async {
    final byStall = cart.groupByStall();

    for (final stallId in byStall.keys) {
      final s = await stalls.getStall(stallId);
      if (s == null) {
        return 'A stall in your cart no longer exists. Please remove items and try again.';
      }

      final ok = TimeUtils.canAcceptOrders(
        isOpen: s.isOpen,
        openTime: s.openTime,
        closeTime: s.closeTime,
        lastOrderCutoffMins: s.lastOrderCutoffMins,
      );

      if (!ok) {
        final cutoff = TimeUtils.lastOrderCutoffLabel(
          s.closeTime,
          s.lastOrderCutoffMins,
        );
        return 'Ordering is closed for ${s.name}. Last order time is $cutoff. Remove its items to place order.';
      }
    }
    return null;
  }

  double _round2(double v) => (v * 100).roundToDouble() / 100.0;

  String _generate6DigitCode() {
    final r = Random();
    final n = r.nextInt(1000000);
    return n.toString().padLeft(6, '0');
  }

  Future<void> _logFirstOrderDiscountTx({
    required String customerId,
    required double baseAmount,
    required double discountAmount,
    required List<String> orderIds,
  }) async {
    final txId = 'tx_${DateTime.now().millisecondsSinceEpoch}';
    await db.collection('subscriptionTransactions').doc(txId).set({
      'txId': txId,
      'customerId': customerId,
      // negative amount because it is a deduction in admin revenue
      'amount': -_round2(discountAmount),
      'durationDays': 0,
      'reason': 'first_purchase_discount',
      'meta': {
        'rate': 0.05,
        'baseAmount': _round2(baseAmount),
        'discountAmount': _round2(discountAmount),
        'orderIds': orderIds,
        'note': '5% off first ever food order',
      },
      'createdAt': Timestamp.now(),
    });
  }

  Future<List<model.Order>> placeOrdersFromCart({
    required String customerId,
    required CartService cart,
  }) async {
    final c = await customers.getById(customerId);
    if (c == null) throw StateError('Customer not found');

    final cartErr = await validateCartCanPlace(cart);
    if (cartErr != null) {
      throw StateError(cartErr);
    }

    // Eligibility: customer has never used the first-order discount before
    // AND they have no prior orders (extra safety)
    bool eligibleDiscount = false;
    if (c.firstPurchaseDiscountUsed == false) {
      final past = await orders.ordersByCustomer(customerId);
      eligibleDiscount = past.isEmpty;
    }

    final premiumActive = c.premiumActive;
    final byStall = cart.groupByStall();
    final created = <model.Order>[];

    // Track totals so we can log discount as a deduction
    double baseTotal = 0.0;
    double discountedTotal = 0.0;

    for (final entry in byStall.entries) {
      final stallId = entry.key;
      final cartItems = entry.value;

      final stall = await stalls.getStall(stallId);
      if (stall == null) {
        throw StateError(
          'A stall in your cart no longer exists. Remove its items and try again.',
        );
      }

      final orderItems = <OrderItem>[];

      for (final ci in cartItems) {
        final menu = await stalls.getMenuItem(stallId, ci.itemId);
        if (menu == null) {
          throw StateError(
            'An item in your cart no longer exists. Remove it and try again.',
          );
        }
        if (!menu.isAvailable) {
          throw StateError(
            'An item in your cart is unavailable now. Remove it and try again.',
          );
        }

        // Effective surplus price must respect last order cutoff
        final effPrice = SurplusUtils.effectivePriceNow(
          item: menu,
          closeTime: stall.closeTime,
          lastOrderCutoffMins: stall.lastOrderCutoffMins,
        );

        final lineBase = effPrice * ci.quantity;
        baseTotal += lineBase;

        // Apply 5% first order discount by reducing the item unit price, rounded to 2 dp
        final unit = eligibleDiscount
            ? _round2(effPrice * 0.95)
            : _round2(effPrice);
        discountedTotal += unit * ci.quantity;

        orderItems.add(
          OrderItem(
            itemId: ci.itemId,
            name: menu.name,
            price: unit,
            prepMins: menu.prepMins,
            quantity: ci.quantity,
            selectedPrefs: List<String>.from(ci.selectedPrefs),
          ),
        );
      }

      final workMins = orderItems.fold<int>(0, (acc, oi) => acc + oi.workMins);
      final code = _generate6DigitCode();

      final suffix = Random().nextInt(100000).toString().padLeft(5, '0');
      final orderId = '${stallId.toUpperCase()}_$suffix';
      final o = model.Order(
        orderId: orderId,
        customerId: customerId,
        stallId: stallId,
        items: orderItems,
        workMins: workMins,
        isFastQueue: premiumActive,
        status: OrderStatus.queued,
        pickupCode: code,
        pickupCodeUsed: false,
        createdAt: DateTime.now(),
      );

      await orders.insert(o);
      created.add(o);
    }

    if (eligibleDiscount) {
      final discountAmount = baseTotal - discountedTotal;

      // Only log if meaningful
      if (discountAmount > 0.004) {
        await _logFirstOrderDiscountTx(
          customerId: customerId,
          baseAmount: baseTotal,
          discountAmount: discountAmount,
          orderIds: created.map((o) => o.orderId).toList(),
        );
      }

      c.firstPurchaseDiscountUsed = true;
      await customers.update(c);
    }

    cart.clear();
    return created;
  }
}
