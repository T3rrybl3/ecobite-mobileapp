import '../repos/firestore/firestore_customer_repo.dart';
import '../repos/firestore/firestore_subscription_repo.dart';

class SubscriptionServiceFS {
  final FirestoreCustomerRepo customers;
  final FirestoreSubscriptionRepo subs;

  SubscriptionServiceFS({required this.customers, required this.subs});

  static const int freeTrialDays = 3;

  /// Plan rules:
  /// - Trial only when the user explicitly chooses it.
  /// - Paid plans (7/30) never get any 5% discount.
  /// - If user buys paid plan without using trial, trial is forfeited (trialUsed becomes true).
  ///
  /// Returns:
  /// - null if success
  /// - error string if failed
  Future<String?> activatePremium({
    required String customerId,
    required int durationDays,
    required double amount,
    required bool isTrial, // NEW
  }) async {
    final c = await customers.getById(customerId);
    if (c == null) return 'Customer not found';

    final now = DateTime.now();

    // Trial only if user explicitly picked it
    if (isTrial) {
      if (c.trialUsed == true) return 'Free trial already used';
      if (durationDays != freeTrialDays) return 'Invalid trial duration';
      if (amount != 0.0) return 'Trial must be free';

      final newUntil = now.add(const Duration(days: freeTrialDays));
      c.isPremium = true;
      c.premiumUntil = newUntil;
      c.trialUsed = true;

      await customers.update(c);

      await subs.addTx(
        customerId: customerId,
        amount: 0.0,
        durationDays: freeTrialDays,
        reason: 'trial',
        meta: {'trialDays': freeTrialDays},
      );

      return null;
    }

    // Paid plan path (7/30)
    // If they buy paid without using trial, they forfeit the trial
    if (c.trialUsed == false) {
      c.trialUsed = true;
    }

    DateTime newUntil;
    final existingUntil = c.premiumUntil;

    if (c.isPremium && existingUntil != null && existingUntil.isAfter(now)) {
      newUntil = existingUntil.add(Duration(days: durationDays));
    } else {
      newUntil = now.add(Duration(days: durationDays));
    }

    c.isPremium = true;
    c.premiumUntil = newUntil;

    await customers.update(c);

    // IMPORTANT: No 5% discount is ever applied to subscriptions
    await subs.addTx(
      customerId: customerId,
      amount: amount,
      durationDays: durationDays,
      reason: 'subscription_purchase',
      meta: {'planDays': durationDays, 'baseAmount': amount},
    );

    return null;
  }

  Future<bool> isPremiumActive(String customerId) async {
    final c = await customers.getById(customerId);
    if (c == null) return false;

    if (!c.isPremium || c.premiumUntil == null) return false;
    if (DateTime.now().isBefore(c.premiumUntil!)) return true;

    c.isPremium = false;
    await customers.update(c);
    return false;
  }
}
