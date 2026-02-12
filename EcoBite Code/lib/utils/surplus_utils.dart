import '../models/menu_item.dart';
import 'time_utils.dart';

class SurplusUtils {
  static bool _hasValidDiscount(MenuItem m) {
    final sp = m.surplusPrice;
    return sp != null && sp > 0 && sp < m.price;
  }

  static bool _scheduleReached(MenuItem m) {
    final sched = m.surplusStartTime;
    if (sched == null) return false;
    if (!TimeUtils.isValidHHMM(sched)) return false;
    return TimeUtils.nowMinutes() >= TimeUtils.hhmmToMinutes(sched);
  }

  static bool _pastLastOrderCutoff({
    required String closeTime,
    required int lastOrderCutoffMins,
  }) {
    if (!TimeUtils.isValidHHMM(closeTime)) return false;
    final closeM = TimeUtils.hhmmToMinutes(closeTime);
    final lastOrderM = closeM - lastOrderCutoffMins;
    final nowM = TimeUtils.nowMinutes();
    return nowM >= lastOrderM;
  }

  /// Surplus is considered "active now" when:
  /// - Not past last order cutoff
  /// - AND either vendor manually enabled
  /// - OR schedule time reached AND vendor has NOT manually turned it off after schedule time today
  static bool isSurplusActiveNow({
    required MenuItem item,
    required String closeTime,
    required int lastOrderCutoffMins,
  }) {
    // Auto off at last order cutoff
    if (_pastLastOrderCutoff(
      closeTime: closeTime,
      lastOrderCutoffMins: lastOrderCutoffMins,
    )) {
      return false;
    }

    // Manual on always wins (until cutoff)
    if (item.isSurplusEnabled) return true;

    // If schedule not reached, not active
    if (!_scheduleReached(item)) return false;

    // Schedule reached, but vendor may have manually turned it off after schedule reached
    final sched = item.surplusStartTime;
    if (sched == null || !TimeUtils.isValidHHMM(sched)) return true;

    final now = DateTime.now();
    final parts = sched.split(':');
    final sh = int.parse(parts[0]);
    final sm = int.parse(parts[1]);
    final schedToday = DateTime(now.year, now.month, now.day, sh, sm);

    final lastManual = item.surplusManualUpdatedAt;
    final vendorTouchedAfterSchedule =
        (lastManual != null && lastManual.isAfter(schedToday));

    // If vendor touched after schedule and the item is currently off,
    // respect that and do NOT auto turn it on again.
    if (vendorTouchedAfterSchedule) return false;

    return true;
  }

  static bool hasDiscountNow({
    required MenuItem item,
    required String closeTime,
    required int lastOrderCutoffMins,
  }) {
    if (!_hasValidDiscount(item)) return false;

    return isSurplusActiveNow(
      item: item,
      closeTime: closeTime,
      lastOrderCutoffMins: lastOrderCutoffMins,
    );
  }

  static double effectivePriceNow({
    required MenuItem item,
    required String closeTime,
    required int lastOrderCutoffMins,
  }) {
    return hasDiscountNow(
          item: item,
          closeTime: closeTime,
          lastOrderCutoffMins: lastOrderCutoffMins,
        )
        ? item.surplusPrice!
        : item.price;
  }
}
