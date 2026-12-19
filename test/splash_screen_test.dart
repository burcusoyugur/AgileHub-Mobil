import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/screens/splash_screen.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';

/// Bekleme ekranını [size] dp boyutunda ve [textScale] yazı boyutuyla açar.
Future<void> _pumpSplash(
  WidgetTester tester, {
  required Size size,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.dark, home: const SplashScreen()),
  );
  // Gösterge sürekli döndüğü için pumpAndSettle bitmez; tek kare yeterli.
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  const sizes = {
    '360 dp genişlikte': Size(360, 640),
    'yatay ekranda': Size(640, 360),
    'tablette': Size(1280, 800),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('$name taşma olmaz ve gösterge ortada durur', (tester) async {
      await _pumpSplash(tester, size: size);

      expect(tester.takeException(), isNull);
      expect(
        tester.getCenter(find.byType(CircularProgressIndicator)),
        Offset(size.width / 2, size.height / 2),
      );
    });
  }

  testWidgets('en büyük yazı boyutunda (2.0) taşma olmaz', (tester) async {
    await _pumpSplash(tester, size: const Size(360, 640), textScale: 2.0);

    expect(tester.takeException(), isNull);
  });
}
