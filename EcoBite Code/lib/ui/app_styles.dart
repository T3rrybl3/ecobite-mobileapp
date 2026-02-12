import 'package:flutter/material.dart';

class AppText {
  static const title = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
  static const subtitle = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
  static const body = TextStyle(fontSize: 14);
  static const muted = TextStyle(fontSize: 13, color: Colors.black54);
}

class AppRadii {
  static const double card = 16;
  static const double pill = 999;
}

class AppShadows {
  static const List<BoxShadow> soft = [
    BoxShadow(blurRadius: 18, offset: Offset(0, 8), color: Color(0x14000000)),
  ];
}
