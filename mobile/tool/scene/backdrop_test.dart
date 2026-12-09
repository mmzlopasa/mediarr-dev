// Makes the pictures of the quiet backdrop, assets/scene/quiet-*.png, from paintSceneGlows. Not part
// of the test suite: run with `flutter test tool/scene/backdrop_test.dart` after changing the glows.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediarr/scene/scene.dart';

void main() {
  // A quarter of a common phone screen: the glows are soft, so stretching them shows no steps.
  const size = Size(270, 585);

  for (final light in [false, true]) {
    test('quiet backdrop, ${light ? 'light' : 'dark'}', () async {
      final recorder = ui.PictureRecorder();
      paintSceneGlows(Canvas(recorder), size, light: light);
      final image = await recorder.endRecording().toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('assets/scene/quiet-${light ? 'light' : 'dark'}.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
}
