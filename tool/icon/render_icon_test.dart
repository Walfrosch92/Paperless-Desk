// Rendert die Bildmarke als App-Symbol (PNG 1024 px):
//   flutter test tool/icon/render_icon_test.dart
// Danach: tool/icon/make_icons.sh (erzeugt .icns und .ico)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:paperless_desk/features/setup/app_mark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> render(WidgetTester tester, String path,
    {required double inset, bool shadow = false, Brightness brightness = Brightness.light, bool rounded = true}) async {
  final key = GlobalKey();
  await tester.pumpWidget(Center(
    child: RepaintBoundary(
      key: key,
      child: SizedBox(
        width: 1024,
        height: 1024,
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(rounded ? (1024 - 2 * inset) * 0.23 : 0),
              boxShadow: shadow
                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 12))]
                  : null,
            ),
            child: AppMark(size: 1024 - 2 * inset, brightness: brightness, rounded: rounded),
          ),
        ),
      ),
    ),
  ));
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    return image.toByteData(format: ui.ImageByteFormat.png);
  });
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('App-Symbol rendern', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    // macOS: Raster von Big Sur (824 px Körper, Schatten).
    await render(tester, 'tool/icon/icon_macos.png', inset: 100);
    // macOS 26+: randlose Ebenen für Icon Composer (hell/dunkel), das System rundet selbst.
    await render(tester, 'macos/Runner/AppIcon.icon/Assets/light.png', inset: 0, rounded: false);
    await render(tester, 'macos/Runner/AppIcon.icon/Assets/dark.png', inset: 0, rounded: false, brightness: Brightness.dark);
    // Windows: fast randlos.
    await render(tester, 'tool/icon/icon_windows.png', inset: 24);
  });
}
