import 'dart:math' as math;

import 'sprint.dart';
import 'task.dart';

/// Özetteki bir görev durumunun satırı: kaç görev, kaç story point.
class StatusBreakdown {
  final TaskStatus status;
  final int taskCount;
  final int storyPoints;

  const StatusBreakdown({
    required this.status,
    required this.taskCount,
    required this.storyPoints,
  });

  factory StatusBreakdown.fromJson(Map<String, dynamic> json) {
    return StatusBreakdown(
      status: TaskStatusExtension.fromString(json['durum'] as String),
      taskCount: json['gorevSayisi'] as int? ?? 0,
      storyPoints: json['storyPoint'] as int? ?? 0,
    );
  }
}

/// Özetteki bir kişinin satırı. Atanmamış görevler tek satırda toplanır
/// (`userId` `null`, ad "Atanmamış").
class MemberBreakdown {
  final String? userId;
  final String name;
  final int taskCount;
  final int storyPoints;
  final int completedStoryPoints;

  const MemberBreakdown({
    required this.userId,
    required this.name,
    required this.taskCount,
    required this.storyPoints,
    required this.completedStoryPoints,
  });

  factory MemberBreakdown.fromJson(Map<String, dynamic> json) {
    return MemberBreakdown(
      userId: json['kullaniciId'] as String?,
      name: json['adSoyad'] as String,
      taskCount: json['gorevSayisi'] as int? ?? 0,
      storyPoints: json['storyPoint'] as int? ?? 0,
      completedStoryPoints: json['tamamlananStoryPoint'] as int? ?? 0,
    );
  }
}

/// Sprintin ilerleme özeti. API: `GET /api/sprintler/{id}/ozet`.
class SprintSummary {
  final int sprintId;
  final String name;
  final SprintStatus status;
  final DateTime startDate;
  final DateTime endDate;
  final int totalDays;
  final int remainingDays;
  final int totalTasks;
  final int completedTasks;
  final int totalStoryPoints;
  final int completedStoryPoints;

  /// Story point'e göre ilerleme yüzdesi (0–100, aşağı yuvarlanmış).
  final int progressPercent;
  final List<StatusBreakdown> statusBreakdown;
  final List<MemberBreakdown> memberBreakdown;

  const SprintSummary({
    required this.sprintId,
    required this.name,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.totalDays,
    required this.remainingDays,
    required this.totalTasks,
    required this.completedTasks,
    required this.totalStoryPoints,
    required this.completedStoryPoints,
    required this.progressPercent,
    required this.statusBreakdown,
    required this.memberBreakdown,
  });

  factory SprintSummary.fromJson(Map<String, dynamic> json) {
    final totalDays = json['toplamGun'] as int? ?? 0;
    // Henüz başlamamış sprintte sunucu bugünden bitişe kadar olan günü
    // gönderir; bu sprintin süresini aşabilir ("13 gün · kalan 23 gün").
    final remainingDays = math.min(json['kalanGun'] as int? ?? 0, totalDays);
    return SprintSummary(
      sprintId: json['sprintId'] as int,
      name: json['ad'] as String,
      status: SprintStatusExtension.fromString(json['durum'] as String),
      startDate: DateTime.parse(json['baslangicTarihi'] as String),
      endDate: DateTime.parse(json['bitisTarihi'] as String),
      totalDays: totalDays,
      remainingDays: remainingDays,
      totalTasks: json['toplamGorev'] as int? ?? 0,
      completedTasks: json['bitenGorev'] as int? ?? 0,
      totalStoryPoints: json['toplamStoryPoint'] as int? ?? 0,
      completedStoryPoints: json['tamamlananStoryPoint'] as int? ?? 0,
      progressPercent: json['ilerlemeYuzdesi'] as int? ?? 0,
      statusBreakdown: (json['durumDagilimi'] as List<dynamic>? ?? const [])
          .map((e) => StatusBreakdown.fromJson(e as Map<String, dynamic>))
          .toList(),
      memberBreakdown: (json['kisiDagilimi'] as List<dynamic>? ?? const [])
          .map((e) => MemberBreakdown.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
