import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/data/sample_data.dart';
import 'package:agilehub_mobil/models/sprint.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/mock_project_service.dart';
import 'package:agilehub_mobil/services/mock_sprint_service.dart';

void main() {
  const projects = MockProjectService(delay: Duration.zero);
  const sprints = MockSprintService(delay: Duration.zero);

  group('MockProjectService', () {
    test('projeleri en yeni oluşturulan önce döner', () async {
      final result = await projects.getProjects();

      expect(result, hasLength(SampleData.projects.length));
      for (var i = 1; i < result.length; i++) {
        expect(result[i - 1].createdAt.isAfter(result[i].createdAt), isTrue);
      }
    });

    test('üyeleri döner', () async {
      final members = await projects.getMembers(1);

      expect(members, SampleData.users);
      expect(members.map((u) => u.firstName), contains('Gözde'));
    });

    test('olmayan projenin üyeleri için 404 fırlatır', () async {
      await expectLater(
        projects.getMembers(999),
        throwsA(
          isA<ApiException>().having((e) => e.isNotFound, 'isNotFound', true),
        ),
      );
    });

    test('olmayan proje için 404 fırlatır', () async {
      await expectLater(
        projects.getProject(999),
        throwsA(
          isA<ApiException>().having((e) => e.isNotFound, 'isNotFound', true),
        ),
      );
    });
  });

  group('MockSprintService', () {
    test(
      'yalnızca istenen projenin sprintlerini yeniden eskiye döner',
      () async {
        final result = await sprints.getSprints(1);

        expect(result, isNotEmpty);
        expect(result.every((s) => s.projectId == 1), isTrue);
        for (var i = 1; i < result.length; i++) {
          expect(result[i - 1].startDate.isAfter(result[i].startDate), isTrue);
        }
      },
    );

    test('sprinti olmayan proje için boş liste döner', () async {
      expect(await sprints.getSprints(3), isEmpty);
    });

    test('olmayan proje için 404 fırlatır', () async {
      await expectLater(sprints.getSprints(999), throwsA(isA<ApiException>()));
    });

    test('örnek veride her projede en fazla bir aktif sprint var', () {
      for (final project in SampleData.projects) {
        final active = SampleData.sprints.where(
          (s) => s.projectId == project.id && s.isActive,
        );
        expect(active.length, lessThanOrEqualTo(1), reason: project.name);
      }
    });
  });

  group('MockSprintService.getSummary', () {
    test('aktif sprintin sayıları örnek verideki görevlerle tutarlı', () async {
      final sprint = SampleData.sprints.firstWhere((s) => s.id == 3);
      final tasks = SampleData.tasks.where((t) => t.sprintId == 3).toList();
      final ozet = await sprints.getSummary(3);

      final toplam = tasks.fold<int>(0, (s, t) => s + (t.storyPoints ?? 0));
      final biten = tasks
          .where((t) => t.status == TaskStatus.done)
          .fold<int>(0, (s, t) => s + (t.storyPoints ?? 0));

      expect(ozet.sprintId, 3);
      expect(ozet.name, sprint.name);
      expect(ozet.status, SprintStatus.active);
      expect(ozet.totalTasks, tasks.length);
      expect(
        ozet.completedTasks,
        tasks.where((t) => t.status == TaskStatus.done).length,
      );
      expect(ozet.totalStoryPoints, toplam);
      expect(ozet.completedStoryPoints, biten);
      expect(ozet.progressPercent, biten * 100 ~/ toplam);
      expect(
        ozet.totalDays,
        sprint.endDate.difference(sprint.startDate).inDays,
      );
      expect(ozet.remainingDays, greaterThan(0));
    });

    test(
      'dört durumun hepsi listede, toplamları görev sayısına eşit',
      () async {
        final ozet = await sprints.getSummary(3);

        expect(ozet.statusBreakdown.map((d) => d.status), TaskStatus.values);
        expect(
          ozet.statusBreakdown.fold<int>(0, (s, d) => s + d.taskCount),
          ozet.totalTasks,
        );
        expect(
          ozet.statusBreakdown.fold<int>(0, (s, d) => s + d.storyPoints),
          ozet.totalStoryPoints,
        );
      },
    );

    test('tamamlanmış sprintte kalan gün 0, planlananda yüzde 0', () async {
      final bitmis = await sprints.getSummary(1);
      final planlanan = await sprints.getSummary(4);

      expect(bitmis.remainingDays, 0);
      expect(bitmis.status, SprintStatus.completed);
      expect(planlanan.progressPercent, 0);
      expect(planlanan.completedStoryPoints, 0);
    });

    test('olmayan sprint için "Sprint bulunamadı" fırlatır', () async {
      await expectLater(
        sprints.getSummary(999),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Sprint bulunamadı')
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    group('calculateSummary', () {
      final sprint = Sprint(
        id: 9,
        projectId: 1,
        name: 'Deneme',
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 14),
        status: SprintStatus.active,
        totalStoryPoints: 0,
        completedStoryPoints: 0,
      );

      Task task(
        int id,
        TaskStatus status,
        int? sp, {
        String? userId,
        String? userName,
      }) => Task(
        id: id,
        projectId: 1,
        sprintId: 9,
        title: 'Görev $id',
        status: status,
        priority: TaskPriority.medium,
        storyPoints: sp,
        assignedUserId: userId,
        assignedUserName: userName,
        createdAt: DateTime(2026, 12, 1),
      );

      test('yüzde aşağı yuvarlanır, kalan gün bitişe göre hesaplanır', () {
        final ozet = MockSprintService.calculateSummary(sprint, [
          task(1, TaskStatus.done, 1),
          task(2, TaskStatus.todo, 2),
        ], today: DateTime(2026, 12, 9, 15));

        expect(ozet.progressPercent, 33); // 1/3
        expect(ozet.totalDays, 13);
        expect(ozet.remainingDays, 5);
      });

      test('story point yoksa yüzde 0, bitiş geçtiyse kalan gün 0', () {
        final ozet = MockSprintService.calculateSummary(sprint, [
          task(1, TaskStatus.done, null),
        ], today: DateTime(2026, 12, 30));

        expect(ozet.progressPercent, 0);
        expect(ozet.remainingDays, 0);
      });

      test(
        'atanmamışlar "Atanmamış" satırında; kişiler SP\'ye göre sıralı',
        () {
          final ozet = MockSprintService.calculateSummary(sprint, [
            task(1, TaskStatus.done, 2, userId: 'gozde'),
            task(2, TaskStatus.todo, 8, userId: 'burcu'),
            task(3, TaskStatus.todo, 1),
            task(4, TaskStatus.done, null),
          ], today: DateTime(2026, 12, 5));

          expect(ozet.memberBreakdown.map((m) => m.name), [
            'Burcu Soyuğur',
            'Gözde Sarı',
            'Atanmamış',
          ]);
          final atanmamis = ozet.memberBreakdown.last;
          expect(atanmamis.userId, isNull);
          expect(atanmamis.taskCount, 2);
          expect(atanmamis.storyPoints, 1);
          expect(atanmamis.completedStoryPoints, 0);
        },
      );
    });
  });

  group('MockSprintService.getBurndown', () {
    DateTime bugun() {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    }

    test('aktif sprint: ilk nokta toplam, ideal 0\'a iner, '
        'bugünden sonrası null', () async {
      final sprint = SampleData.sprints.firstWhere((s) => s.id == 3);
      final burndown = await sprints.getBurndown(3);

      expect(burndown.sprintId, 3);
      expect(burndown.totalStoryPoints, sprint.totalStoryPoints);
      expect(
        burndown.points,
        hasLength(sprint.endDate.difference(sprint.startDate).inDays + 1),
      );
      expect(burndown.points.first.date, sprint.startDate);
      expect(burndown.points.first.ideal, sprint.totalStoryPoints);
      expect(burndown.points.first.remaining, sprint.totalStoryPoints);
      expect(burndown.points.last.ideal, 0);

      for (final point in burndown.points) {
        if (point.date.isAfter(bugun())) {
          expect(point.remaining, isNull, reason: '${point.date}');
        } else {
          expect(point.remaining, isNotNull, reason: '${point.date}');
        }
      }

      // Bugün kalan = toplam − biten SP (biten görevlerin hepsi bugüne kadar).
      final bugunku = burndown.points.lastWhere((p) => p.remaining != null);
      expect(
        bugunku.remaining,
        sprint.totalStoryPoints - sprint.completedStoryPoints,
      );
    });

    test('tamamlanmış sprintte kalan son gün 0 olur', () async {
      final burndown = await sprints.getBurndown(1);

      expect(burndown.points.every((p) => p.remaining != null), isTrue);
      expect(burndown.points.last.remaining, 0);
    });

    test('planlanan sprintte bütün kalanlar null', () async {
      final burndown = await sprints.getBurndown(4);

      expect(burndown.totalStoryPoints, greaterThan(0));
      expect(burndown.hasStarted, isFalse);
    });

    test('olmayan sprint için "Sprint bulunamadı" fırlatır', () async {
      await expectLater(
        sprints.getBurndown(999),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Sprint bulunamadı')
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('biten görevler geçen günlere eşit aralıkla dağıtılır', () {
      // 1–14 Aralık, bugün 6 Aralık: geçen süre 5 gün, 2 biten görev
      // → 1+5/3 ≈ 3 Aralık (5 SP) ve 1+10/3 ≈ 4 Aralık (3 SP).
      final sprint = Sprint(
        id: 50,
        projectId: 1,
        name: 'Deneme',
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 14),
        status: SprintStatus.active,
        totalStoryPoints: 16,
        completedStoryPoints: 8,
      );
      Task gorev(int id, TaskStatus status, int? sp) => Task(
        id: id,
        projectId: 1,
        sprintId: 50,
        title: 'Görev $id',
        status: status,
        priority: TaskPriority.medium,
        storyPoints: sp,
        createdAt: DateTime(2026, 11, 30),
      );

      final burndown = MockSprintService.calculateBurndown(sprint, [
        gorev(1, TaskStatus.done, 5),
        gorev(2, TaskStatus.done, 3),
        gorev(3, TaskStatus.inProgress, 8),
        gorev(4, TaskStatus.todo, null),
      ], today: DateTime(2026, 12, 6, 15, 30));

      expect(burndown.totalStoryPoints, 16);
      expect(burndown.points, hasLength(14));
      expect(burndown.points.take(7).map((p) => p.remaining), [
        16,
        16,
        11,
        8,
        8,
        8,
        null,
      ]);
      expect(burndown.points.skip(6).every((p) => p.remaining == null), isTrue);
      expect(burndown.points.first.ideal, 16);
      expect(burndown.points[13].ideal, 0);
      expect(burndown.points[1].ideal, closeTo(16 - 16 / 13, 0.01));
    });
  });

  test('Sprint JSON dönüşümü API alan adlarını korur', () {
    final sprint = SampleData.sprints.firstWhere((s) => s.isActive);
    final copy = Sprint.fromJson(sprint.toJson());

    expect(copy.id, sprint.id);
    expect(copy.status, SprintStatus.active);
    expect(sprint.toJson()['durum'], 'Aktif');
    expect(copy.completedStoryPoints, sprint.completedStoryPoints);
  });
}
