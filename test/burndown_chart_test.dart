import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/models/burndown.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';
import 'package:agilehub_mobil/widgets/burndown_chart.dart';

/// 6–20 Aralık (15 gün) sprint. [bugun] günün sırası (0'dan); ondan sonraki
/// günlerde kalan null. [bugun] null ise sprint başlamamıştır.
Burndown _burndown({int toplam = 21, int? bugun = 5}) {
  final kalanlar = [21, 21, 16, 13, 13, 13];
  return Burndown(
    sprintId: 3,
    totalStoryPoints: toplam,
    points: [
      for (var i = 0; i < 15; i++)
        BurndownPoint(
          date: DateTime(2026, 12, 6 + i),
          ideal: toplam - toplam * i / 14,
          remaining: bugun != null && i <= bugun
              ? (toplam == 0 ? 0 : kalanlar[i])
              : null,
        ),
    ],
  );
}

/// Gözde'nin özet ekranındaki gibi kartın içinde, kaydırılabilir sayfada.
Widget _sayfa(Burndown data) {
  return MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: BurndownChart(data: data),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('ideal ve kalan çizgileri çizilir, kalan bugün durur', (
    tester,
  ) async {
    await tester.pumpWidget(_sayfa(_burndown()));
    await tester.pumpAndSettle();

    final chart = tester.widget<LineChart>(find.byType(LineChart));
    final [ideal, kalan] = chart.data.lineBarsData;

    expect(ideal.spots, hasLength(15));
    expect(ideal.dashArray, isNotNull);
    expect(ideal.spots.first.y, 21);
    expect(ideal.spots.last.y, 0);
    // 6 gün (başlangıç → bugün) çizilir, sonrası boş.
    expect(kalan.spots.map((s) => s.y), [21, 21, 16, 13, 13, 13]);
    expect(kalan.dashArray, isNull);

    expect(find.text('İdeal'), findsOneWidget);
    expect(find.text('Kalan'), findsOneWidget);
    expect(find.text('06.12'), findsOneWidget);

    // Ekran okuyucu grafiği tek cümleyle okur.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      find.bySemanticsLabel(
        'Burndown grafiği: toplam 21 SP, şu an kalan 13 SP',
      ),
      findsOneWidget,
    );
    semantics.dispose();
    expect(
      tester.getSize(find.byType(LineChart)).height,
      BurndownChart.chartHeight,
    );
  });

  testWidgets('toplam story point 0 ise grafik yerine açıklama gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(_sayfa(_burndown(toplam: 0)));

    expect(find.text('Bu sprintte story point yok.'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('sprint başlamadıysa grafik yerine açıklama gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(_sayfa(_burndown(bugun: null)));

    expect(find.text('Sprint başlayınca grafik çizilir.'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('360 px genişlikte taşmaz, tarih etiketleri seyrekleşir', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_sayfa(_burndown()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(LineChart)).width, lessThan(360));

    // 15 günün hepsi yazılmaz; dar ekranda 2–3 günde bir etiket.
    final etiketler = find.textContaining(RegExp(r'^\d\d\.12$'));
    expect(etiketler.evaluate().length, inInclusiveRange(3, 8));
  });

  testWidgets('en büyük yazıda (2.0) eksen etiketleri bölünmez, çakışmaz', (
    tester,
  ) async {
    // Yatay Pixel 7 (915×412 dp): birden çok tarih etiketi sığar.
    tester.view.physicalSize = const Size(2745, 1236);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(_sayfa(_burndown()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // y ekseni: "25" gibi iki basamaklı sayılar rakam rakam alt alta
    // bölünmez; hepsi tek basamaklı "0" ile aynı yükseklikte.
    final tekSatir = tester.getSize(find.text('0')).height;
    for (final sayi in ['5', '10', '15', '20', '25']) {
      expect(tester.getSize(find.text(sayi)).height, tekSatir, reason: sayi);
    }

    // x ekseni: tarih etiketleri birbirinin üstüne binmez.
    final tarihler =
        find
            .textContaining(RegExp(r'^\d\d\.12$'))
            .evaluate()
            .map((e) => tester.getRect(find.byWidget(e.widget)))
            .toList()
          ..sort((a, b) => a.left.compareTo(b.left));
    expect(tarihler.length, greaterThanOrEqualTo(2));
    for (var i = 1; i < tarihler.length; i++) {
      expect(tarihler[i].left, greaterThanOrEqualTo(tarihler[i - 1].right));
    }
  });

  group('tooltipText', () {
    test('kalanı olan gün: tarih, kalan ve ideal', () {
      final metin = BurndownChart.tooltipText(
        BurndownPoint(date: DateTime(2026, 12, 3), ideal: 24, remaining: 21),
      );

      expect(metin, '3 Ara · Kalan 21 SP · İdeal 24');
    });

    test('bugünden sonraki gün: yalnızca ideal, ondalık virgülle', () {
      final metin = BurndownChart.tooltipText(
        BurndownPoint(date: DateTime(2027, 1, 15), ideal: 7.5),
      );

      expect(metin, '15 Oca · İdeal 7,5');
    });
  });
}
