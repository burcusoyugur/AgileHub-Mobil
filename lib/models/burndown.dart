/// Burndown grafiğinin bir günü.
class BurndownPoint {
  final DateTime date;

  /// İdeal çizgi: toplam story point'ten sprintin son günü 0'a doğrusal iner.
  final double ideal;

  /// O günün sonunda bitmemiş story point. Bugünden sonraki günlerde ve
  /// planlanan sprintte `null` (çizgi bugün durur).
  final int? remaining;

  const BurndownPoint({
    required this.date,
    required this.ideal,
    this.remaining,
  });

  factory BurndownPoint.fromJson(Map<String, dynamic> json) {
    return BurndownPoint(
      date: DateTime.parse(json['gun'] as String),
      // Sunucu 34.0'ı 34 olarak da gönderebilir.
      ideal: (json['ideal'] as num).toDouble(),
      remaining: (json['kalan'] as num?)?.toInt(),
    );
  }
}

/// Sprintin burndown verisi: başlangıçtan bitişe her gün için bir nokta
/// (iki uç dahil). API: `GET /api/sprintler/{id}/burndown`.
class Burndown {
  final int sprintId;
  final int totalStoryPoints;
  final List<BurndownPoint> points;

  const Burndown({
    required this.sprintId,
    required this.totalStoryPoints,
    required this.points,
  });

  /// En az bir günün kalan değeri varsa sprint başlamıştır.
  bool get hasStarted => points.any((p) => p.remaining != null);

  factory Burndown.fromJson(Map<String, dynamic> json) {
    return Burndown(
      sprintId: json['sprintId'] as int,
      totalStoryPoints: json['toplamStoryPoint'] as int? ?? 0,
      points: (json['noktalar'] as List<dynamic>? ?? const [])
          .map((e) => BurndownPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
