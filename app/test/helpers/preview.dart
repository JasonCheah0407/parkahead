import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show GlobalKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the bundled Outfit font so test screenshots use the real typeface
Future<void> loadAppFonts() async {
  final loader = FontLoader('Outfit');
  for (final f in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/Outfit-$f.ttf'));
  }
  await loader.load();

  // Icons are drawn from the Material Icons font, which tests do not load by themselves
  final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

/// Saves what is inside [boundaryKey] as a PNG under build/preview/ (for looking at, not for comparing)
Future<void> savePreview(WidgetTester tester, GlobalKey boundaryKey, String name) async {
  await tester.runAsync(() async {
    final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final file = File('build/preview/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes.buffer.asUint8List());
  });
}
