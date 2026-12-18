// test/helpers/narrow_viewport.dart
// Jendela sempit 640x800 logis, ukuran tipikal satu sisi split-screen tablet.

import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';

void setNarrowViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
