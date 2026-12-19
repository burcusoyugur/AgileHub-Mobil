import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/screens/register_screen.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';

/// Ekranı [width] x [height] dp yapar. [textScale] telefonun "Yazı tipi
/// boyutu" ayarıdır (Android'de en büyük ayar 2.0), [keyboard] açık klavyenin
/// yüksekliğidir.
void _setScreen(
  WidgetTester tester, {
  double width = 360,
  double height = 780,
  double textScale = 1.0,
  double keyboard = 0,
}) {
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Kayıt ekranını uygulamanın koyu temasıyla açar.
Future<void> _pumpRegister(WidgetTester tester) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: MaterialApp(theme: AppTheme.dark, home: const RegisterScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

/// Boş formu gönderir; doğrulama mesajları çıkar, sunucuya istek gitmez.
Future<void> _submitEmpty(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Kayıt Ol'));
  await tester.tap(find.text('Kayıt Ol'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('360 dp genişlikte taşma olmaz', (tester) async {
    _setScreen(tester);
    await _pumpRegister(tester);
    expect(tester.takeException(), isNull);

    // Dört alanın doğrulama mesajı birden çıktığında da sığmalı.
    await _submitEmpty(tester);
    expect(find.text('Ad soyad boş olamaz'), findsOneWidget);
    expect(find.text('Şifre tekrarı boş olamaz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final textScale in [1.5, 2.0]) {
    testWidgets(
      'yazı boyutu $textScale iken taşma olmaz, hata mesajı kesilmez',
      (tester) async {
        _setScreen(tester, textScale: textScale);
        await _pumpRegister(tester);
        await _submitEmpty(tester);

        expect(tester.takeException(), isNull);
        // Tema errorMaxLines vermeseydi mesaj tek satırda "…" ile kesilirdi.
        final message = tester.renderObject<RenderParagraph>(
          find.text('Şifre tekrarı boş olamaz'),
        );
        expect(message.didExceedMaxLines, isFalse);
      },
    );
  }

  testWidgets('klavye açıkken son düğmeye kaydırılarak ulaşılır', (
    tester,
  ) async {
    _setScreen(tester, keyboard: 300);
    await _pumpRegister(tester);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Zaten hesabınız var mı? Giriş yapın'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Zaten hesabınız var mı? Giriş yapın').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('dokunma hedefleri en az 48 dp', (tester) async {
    _setScreen(tester);
    await _pumpRegister(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
