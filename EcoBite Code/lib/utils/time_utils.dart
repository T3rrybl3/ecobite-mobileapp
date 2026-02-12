import 'package:flutter/material.dart';

class TimeUtils {
  static final _hhmm = RegExp(r'^\d{2}:\d{2}$');

  static bool isValidHHMM(String s) {
    if (!_hhmm.hasMatch(s.trim())) return false;
    final parts = s.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return false;
    return h >= 0 && h <= 23 && m >= 0 && m <= 59;
  }

  static int hhmmToMinutes(String hhmm) {
    final parts = hhmm.trim().split(':');
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    return h * 60 + m;
  }

  static int nowMinutes() {
    final n = TimeOfDay.now();
    return n.hour * 60 + n.minute;
  }

  /// True if ordering is allowed right now for this stall.
  static bool canAcceptOrders({
    required bool isOpen,
    required String openTime,
    required String closeTime,
    required int lastOrderCutoffMins,
  }) {
    if (!isOpen) return false;
    if (!isValidHHMM(openTime) || !isValidHHMM(closeTime)) return false;

    final openM = hhmmToMinutes(openTime);
    final closeM = hhmmToMinutes(closeTime);
    final nowM = nowMinutes();

    final lastOrderM = closeM - lastOrderCutoffMins;

    // Assumption: open and close are same-day times (not overnight).
    if (closeM <= openM) return false;

    final withinOpenHours = nowM >= openM && nowM < closeM;
    final beforeLastOrderCutoff = nowM < lastOrderM;

    return withinOpenHours && beforeLastOrderCutoff;
  }

  static String lastOrderCutoffLabel(String closeTime, int cutoffMins) {
    if (!isValidHHMM(closeTime)) return '-';
    final closeM = hhmmToMinutes(closeTime);
    final lastM = closeM - cutoffMins;
    final h = (lastM ~/ 60).clamp(0, 23);
    final m = (lastM % 60).clamp(0, 59);
    final hh = h.toString().padLeft(2, '0');
    final mm = m.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
