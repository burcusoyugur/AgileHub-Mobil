import 'package:flutter/foundation.dart';

import '../data/sample_data.dart';
import '../models/burndown.dart';
import '../models/sprint.dart';
import '../models/sprint_summary.dart';
import '../models/user.dart';
import '../models/task.dart';
import 'api_exception.dart';
import 'sprint_service.dart';

/// [SampleData] ile çalışan SAHTE sprint servisi.
class MockSprintService implements SprintService {
  final Duration delay;

  const MockSprintService({this.delay = const Duration(milliseconds: 500)});

  @override
  Future<List<Sprint>> getSprints(int projectId) async {
    await Future.delayed(delay);
    // API'de olmayan projenin sprintleri istenirse 404 döner.
    if (!SampleData.projects.any((p) => p.id == projectId)) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    return SampleData.sprints.where((s) => s.projectId == projectId).toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<Sprint> getSprint(int id) async {
    await Future.delayed(delay);
    for (final sprint in SampleData.sprints) {
      if (sprint.id == id) return sprint;
    }
    throw const ApiException('Sprint bulunamadı', statusCode: 404);
  }

  @override
  Future<Burndown> getBurndown(int sprintId) async {
    final sprint = await getSprint(sprintId);
    final tasks = SampleData.tasks.where((t) => t.sprintId == sprintId);
    return calculateBurndown(sprint, tasks, today: DateTime.now());
  }

  @override
  Future<SprintSummary> getSummary(int sprintId) async {
    final sprint = await getSprint(sprintId);
    final tasks = SampleData.tasks.where((t) => t.sprintId == sprintId);
    return calculateSummary(sprint, tasks, today: DateTime.now());
  }

  /// Web'deki `SprintOzetiServisi` ile aynı kurallar:
  /// - İlerleme story point'e göre, aşağı yuvarlanır; toplam 0 ise 0.
  /// - Toplam gün bitiş − başlangıç; kalan gün bitişe kalan gün (bitmiş ve
  ///   iptal edilmiş sprintte 0, geçmişe düşmez).
  /// - Durum dağılımı dört durumu da içerir (boş olsa da).
  /// - Kişi dağılımı en çok story point önce, eşitlikte ada göre;
  ///   atanmamışlar tek "Atanmamış" satırında.
  @visibleForTesting
  static SprintSummary calculateSummary(
    Sprint sprint,
    Iterable<Task> tasks, {
    required DateTime today,
  }) {
    DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
    int points(Iterable<Task> list) =>
        list.fold<int>(0, (sum, t) => sum + (t.storyPoints ?? 0));

    final list = tasks.toList();
    final done = list.where((t) => t.status == TaskStatus.done).toList();
    final totalSp = points(list);
    final doneSp = points(done);

    final start = dateOnly(sprint.startDate);
    final end = dateOnly(sprint.endDate);
    final finished =
        sprint.status == SprintStatus.completed ||
        sprint.status == SprintStatus.cancelled;
    final remaining = finished
        ? 0
        : end.difference(dateOnly(today)).inDays.clamp(0, 1 << 30);

    final byUser = <String?, List<Task>>{};
    for (final task in list) {
      byUser.putIfAbsent(task.assignedUserId, () => []).add(task);
    }
    String nameOf(String? userId, List<Task> group) {
      if (userId == null) return 'Atanmamış';
      for (final User user in SampleData.users) {
        if (user.id == userId) return user.fullName;
      }
      return group.first.assignedUserName ?? 'Atanmamış';
    }

    final members = [
      for (final entry in byUser.entries)
        MemberBreakdown(
          userId: entry.key,
          name: nameOf(entry.key, entry.value),
          taskCount: entry.value.length,
          storyPoints: points(entry.value),
          completedStoryPoints: points(
            entry.value.where((t) => t.status == TaskStatus.done),
          ),
        ),
    ]..sort((a, b) {
        final bySp = b.storyPoints.compareTo(a.storyPoints);
        return bySp != 0 ? bySp : a.name.compareTo(b.name);
      });

    return SprintSummary(
      sprintId: sprint.id,
      name: sprint.name,
      status: sprint.status,
      startDate: sprint.startDate,
      endDate: sprint.endDate,
      totalDays: end.isBefore(start) ? 0 : end.difference(start).inDays,
      remainingDays: remaining,
      totalTasks: list.length,
      completedTasks: done.length,
      totalStoryPoints: totalSp,
      completedStoryPoints: doneSp,
      progressPercent: totalSp > 0 ? doneSp * 100 ~/ totalSp : 0,
      statusBreakdown: [
        for (final status in TaskStatus.values)
          StatusBreakdown(
            status: status,
            taskCount: list.where((t) => t.status == status).length,
            storyPoints: points(list.where((t) => t.status == status)),
          ),
      ],
      memberBreakdown: members,
    );
  }

  /// Web'deki `BurndownServisi` ile aynı kurallar; [SampleData]'da görevlerin
  /// bitiş tarihi olmadığı için web'deki demo verisi gibi tahmin edilir:
  /// n biten görevden i'ncisi (0'dan) başlangıç + (i+1)·süre/(n+1) gün sonra
  /// bitmiş sayılır. Süre, sprintin bugüne kadar geçen gün sayısıdır
  /// (tamamlanmış sprintte bütün sprint); böylece gelecek tarih çıkmaz.
  @visibleForTesting
  static Burndown calculateBurndown(
    Sprint sprint,
    Iterable<Task> tasks, {
    required DateTime today,
  }) {
    DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime addDays(DateTime d, int days) =>
        DateTime(d.year, d.month, d.day + days);

    final start = dateOnly(sprint.startDate);
    final end = dateOnly(sprint.endDate);
    final todayDate = dateOnly(today);
    final dayCount = end.isBefore(start) ? 1 : end.difference(start).inDays + 1;

    final total = tasks.fold<int>(0, (sum, t) => sum + (t.storyPoints ?? 0));

    // Biten görevlerin tahmini bitiş günleri.
    final done = tasks.where((t) => t.status == TaskStatus.done).toList();
    final last = end.isBefore(todayDate) ? end : todayDate;
    final elapsed = last.isBefore(start) ? 0 : last.difference(start).inDays;
    final doneDays = <({DateTime day, int storyPoints})>[
      for (var i = 0; i < done.length; i++)
        (
          day: addDays(start, ((i + 1) * elapsed / (done.length + 1)).round()),
          storyPoints: done[i].storyPoints ?? 0,
        ),
    ];

    final points = <BurndownPoint>[];
    for (var i = 0; i < dayCount; i++) {
      final day = addDays(start, i);
      final ideal = dayCount == 1 ? 0.0 : total - total * i / (dayCount - 1);

      int? remaining;
      if (sprint.status != SprintStatus.planned && !day.isAfter(todayDate)) {
        remaining =
            total -
            doneDays
                .where((d) => !d.day.isAfter(day))
                .fold<int>(0, (sum, d) => sum + d.storyPoints);
      }

      points.add(
        BurndownPoint(
          date: day,
          ideal: (ideal * 100).round() / 100,
          remaining: remaining,
        ),
      );
    }

    return Burndown(
      sprintId: sprint.id,
      totalStoryPoints: total,
      points: points,
    );
  }
}
