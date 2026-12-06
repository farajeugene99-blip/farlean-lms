import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => kIsWeb
      ? super.dragDevices.union(const {
          PointerDeviceKind.mouse,
          PointerDeviceKind.touch,
          PointerDeviceKind.trackpad,
        })
      : super.dragDevices;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      kIsWeb ? const ClampingScrollPhysics() : super.getScrollPhysics(context);
}
