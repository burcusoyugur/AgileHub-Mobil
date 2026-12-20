import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/burndown.dart';

/// Sprintin kalan story point'ini gün gün ideal çizgiyle karşılaştıran grafik.
///
/// Veriyi kendisi yüklemez; yüklemeyi kullanan ekran yapar:
/// `BurndownChart(data: await sprintService.getBurndown(sprintId))`.
///
/// "İdeal" kesikli, "Kalan" dolu ve noktalı çizilir; kalan çizgisi bugün durur.
/// Toplam story point 0 ise ya da sprint henüz başlamadıysa grafik yerine
/// kısa bir açıklama gösterilir.
///
/// İdeal çizgi `colorScheme.onSurfaceVariant` ile çizilir (web'deki
/// `--ah-soluk`): koyu temadaki `outline` %35 saydam olduğu için kesikli
/// çizgide fazla silik kalıyordu.
class BurndownChart extends StatelessWidget {
  final Burndown data;

  const BurndownChart({super.key, required this.data});

  /// Grafiğin yüksekliği; altındaki açıklama satırı buna dahil değil.
  static const double chartHeight = 220;

  /// Sol eksendeki SP etiketleri için ayrılan genişlik.
  static const double _leftReserved = 32;

  /// Alt eksende bir tarih etiketine ayrılan genişlik (360 px'te 2–3 günde
  /// bir etiket sığar).
  static const double _labelWidth = 36;

  /// Alt eksendeki tarih etiketleri için ayrılan yükseklik.
  static const double _bottomReserved = 24;

  /// fl_chart'ın eksen ile etiket arasında bıraktığı boşluk
  /// (`SideTitleWidget.space` varsayılanı).
  static const double _titleSpace = 8;

  static const _months = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];

  /// Dokununca görünen metin: `3 Ara · Kalan 21 SP · İdeal 24`.
  /// Kalan değeri olmayan günlerde (bugünden sonrası) yalnızca ideal yazılır.
  @visibleForTesting
  static String tooltipText(BurndownPoint point) {
    final parts = ['${point.date.day} ${_months[point.date.month - 1]}'];
    if (point.remaining != null) parts.add('Kalan ${point.remaining} SP');
    parts.add('İdeal ${_formatNumber(point.ideal)}');
    return parts.join(' · ');
  }

  /// 24.0 → `24`, 19.5 → `19,5` (en fazla bir ondalık, Türkçe virgül).
  static String _formatNumber(double value) {
    final rounded = (value * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
    return rounded.toStringAsFixed(1).replaceAll('.', ',');
  }

  /// x ekseni etiketi: `gg.aa`.
  static String _shortDate(DateTime date) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(date.day)}.${twoDigits(date.month)}';
  }

  /// y ekseninde 4-6 çizgi olacak şekilde yuvarlak bir aralık.
  static int _yStep(int total) {
    if (total <= 5) return 1;
    if (total <= 12) return 2;
    if (total <= 30) return 5;
    if (total <= 60) return 10;
    return 20;
  }

  @override
  Widget build(BuildContext context) {
    if (data.totalStoryPoints == 0) {
      return const _ChartMessage('Bu sprintte story point yok.');
    }
    if (!data.hasStarted) {
      return const _ChartMessage('Sprint başlayınca grafik çizilir.');
    }

    final colors = Theme.of(context).colorScheme;
    final lastRemaining = data.points
        .lastWhere((p) => p.remaining != null)
        .remaining;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label:
              'Burndown grafiği: toplam ${data.totalStoryPoints} SP, '
              'şu an kalan $lastRemaining SP',
          // Eksen yazıları tek tek okunmasın; yalnızca yukarıdaki özet okunur.
          child: ExcludeSemantics(
            child: SizedBox(
              height: chartHeight,
              child: LayoutBuilder(
                builder: (context, constraints) => LineChart(
                  _chartData(context, constraints.maxWidth),
                  duration: Duration.zero,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            children: [
              _LegendItem(
                color: colors.onSurfaceVariant,
                label: 'İdeal',
                dashed: true,
              ),
              _LegendItem(color: colors.primary, label: 'Kalan'),
            ],
          ),
        ),
      ],
    );
  }

  LineChartData _chartData(BuildContext context, double width) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final points = data.points;
    final maxX = math.max(points.length - 1, 1).toDouble();

    final yStep = _yStep(data.totalStoryPoints);
    final maxY = ((data.totalStoryPoints / yStep).ceil() * yStep).toDouble();

    // Büyük yazıda eksen etiketleri de büyür. Ayrılan yerler sabit kalırsa y
    // sayıları rakam rakam bölünür, tarihler üst üste biner; bu yüzden en
    // geniş etiketler ölçülür. Normal boyutta sabit değerler yeterli.
    final textScaler = MediaQuery.textScalerOf(context);
    Size measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final dateSize = measure('00.00');
    final leftReserved = math.max(
      _leftReserved,
      measure(maxY.toInt().toString()).width + _titleSpace + 2,
    );
    final labelWidth = math.max(_labelWidth, dateSize.width + 6);
    final bottomReserved = math.max(
      _bottomReserved,
      dateSize.height + _titleSpace,
    );

    // Dar ekranda etiketler sığsın diye çok gün varsa 2-3 günde bir etiket.
    final maxLabels = math.max(
      2,
      ((width - leftReserved) / labelWidth).floor(),
    );
    final xStep = math.max(1, ((points.length - 1) / (maxLabels - 1)).ceil());

    return LineChartData(
      minX: 0,
      maxX: maxX,
      minY: 0,
      maxY: maxY,
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var i = 0; i < points.length; i++)
              FlSpot(i.toDouble(), points[i].ideal),
          ],
          color: colors.onSurfaceVariant,
          barWidth: 2,
          dashArray: const [6, 4],
          dotData: const FlDotData(show: false),
        ),
        LineChartBarData(
          // null günler çizilmez: çizgi bugün durur.
          spots: [
            for (var i = 0; i < points.length; i++)
              if (points[i].remaining != null)
                FlSpot(i.toDouble(), points[i].remaining!.toDouble()),
          ],
          color: colors.primary,
          barWidth: 2.5,
          dotData: FlDotData(
            getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
              radius: 3,
              color: colors.primary,
              strokeWidth: 0,
            ),
          ),
        ),
      ],
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: yStep.toDouble(),
        getDrawingHorizontalLine: (_) =>
            FlLine(color: colors.outlineVariant, strokeWidth: 1),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border(bottom: BorderSide(color: colors.outline)),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: leftReserved,
            interval: yStep.toDouble(),
            getTitlesWidget: (value, meta) => SideTitleWidget(
              axisSide: meta.axisSide,
              child: Text(value.toInt().toString(), style: labelStyle),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: bottomReserved,
            interval: xStep.toDouble(),
            maxIncluded: false,
            getTitlesWidget: (value, meta) {
              final index = value.round();
              if (index < 0 || index >= points.length || index % xStep != 0) {
                return const SizedBox.shrink();
              }
              return SideTitleWidget(
                axisSide: meta.axisSide,
                child: Text(_shortDate(points[index].date), style: labelStyle),
              );
            },
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        getTouchedSpotIndicator: (bar, indexes) => [
          for (final _ in indexes)
            TouchedSpotIndicatorData(
              FlLine(color: colors.outline, strokeWidth: 1),
              const FlDotData(show: false),
            ),
        ],
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => colors.surfaceContainerHighest,
          // "10 Ara · Kalan 13 SP · İdeal 15" tek satıra sığsın.
          maxContentWidth: 220,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          // Aynı gündeki iki çizgi için tek satır: ilk öğe metni taşır.
          getTooltipItems: (spots) => [
            for (var i = 0; i < spots.length; i++)
              i == 0
                  ? LineTooltipItem(
                      tooltipText(points[spots[i].x.round()]),
                      TextStyle(color: colors.onSurface, fontSize: 12),
                    )
                  : null,
          ],
        ),
      ),
    );
  }
}

/// Grafik çizilemediğinde (SP yok, sprint başlamadı) gösterilen açıklama.
class _ChartMessage extends StatelessWidget {
  final String message;

  const _ChartMessage(this.message);

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.show_chart, size: 32, color: color),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: color),
          ),
        ],
      ),
    );
  }
}

/// Açıklama satırındaki bir öğe: çizgi örneği + ad.
class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const _LegendItem({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget segment(double width) =>
        Container(width: width, height: 2.5, color: color);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [segment(6), const SizedBox(width: 3), segment(6)],
          )
        else
          segment(15),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
