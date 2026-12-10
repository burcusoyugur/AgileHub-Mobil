import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/data/sample_data.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/mock_task_service.dart';

Matcher _apiException(String message, int statusCode) => isA<ApiException>()
    .having((e) => e.message, 'message', message)
    .having((e) => e.statusCode, 'statusCode', statusCode);

void main() {
  const service = MockTaskService(delay: Duration.zero);

  group('MockTaskService', () {
    test('sprintin görevlerini döner', () async {
      // Proje 1'in aktif sprinti.
      final result = await service.getSprintTasks(3);

      expect(result, isNotEmpty);
      expect(result.every((t) => t.sprintId == 3), isTrue);
      expect(
        result.length,
        SampleData.tasks.where((t) => t.sprintId == 3).length,
      );
    });

    test('olmayan sprint için "Sprint bulunamadı" fırlatır', () async {
      await expectLater(
        service.getSprintTasks(999),
        throwsA(_apiException('Sprint bulunamadı', 404)),
      );
    });

    test('proje görevlerini döner, hepsi o projeye ait olur', () async {
      final result = await service.getProjectTasks(1);

      expect(result, isNotEmpty);
      expect(result.every((t) => t.projectId == 1), isTrue);
    });

    test('backlogOnly yalnızca sprinte atanmamış görevleri döner', () async {
      final result = await service.getProjectTasks(1, backlogOnly: true);

      expect(result, isNotEmpty);
      expect(
        result.every((t) => t.projectId == 1 && t.sprintId == null),
        isTrue,
      );
    });

    test('olmayan proje için "Proje bulunamadı" fırlatır', () async {
      await expectLater(
        service.getProjectTasks(999),
        throwsA(_apiException('Proje bulunamadı', 404)),
      );
    });

    test('filtreyi TaskFilter.matches ile uygular', () async {
      const filtre = TaskFilter(query: 'GİRİŞ', priority: TaskPriority.high);

      final result = await service.getProjectTasks(1, filter: filtre);

      final beklenen = SampleData.tasks
          .where((t) => t.projectId == 1 && filtre.matches(t))
          .map((t) => t.id);
      expect(result, isNotEmpty);
      expect(result.map((t) => t.id), beklenen);
      expect(
        result.every(
          (t) =>
              t.priority == TaskPriority.high &&
              '${t.title} ${t.description}'.toLowerCase().contains('giriş'),
        ),
        isTrue,
      );
    });

    test('backlogOnly filtreyle birleşir', () async {
      final result = await service.getProjectTasks(
        1,
        backlogOnly: true,
        filter: const TaskFilter(status: TaskStatus.todo),
      );

      expect(
        result.every((t) => t.sprintId == null && t.status == TaskStatus.todo),
        isTrue,
      );
    });

    test('eşleşen görev yoksa boş liste döner', () async {
      final result = await service.getProjectTasks(
        1,
        filter: const TaskFilter(query: 'bu metin hiçbir görevde yok'),
      );

      expect(result, isEmpty);
    });

    test('tek görevi getirir', () async {
      final ilk = SampleData.tasks.first;

      final task = await service.getTask(ilk.id);

      expect(task.id, ilk.id);
      expect(task.title, ilk.title);
    });

    test('olmayan görev için "Görev bulunamadı" fırlatır', () async {
      await expectLater(
        service.getTask(999999),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('MockTaskService.updateStatus', () {
    // Değişiklikler sınıf düzeyinde tutulduğu için her testten sonra silinir.
    tearDown(MockTaskService.resetStatusOverrides);

    test(
      'güncel görevi döner; sonraki okumalarda yeni durum görünür',
      () async {
        final gorev = SampleData.tasks.firstWhere(
          (t) => t.sprintId == 3 && t.status != TaskStatus.testing,
        );

        final guncel = await service.updateStatus(gorev.id, TaskStatus.testing);

        expect(guncel.id, gorev.id);
        expect(guncel.status, TaskStatus.testing);

        final sprint = await service.getSprintTasks(3);
        expect(
          sprint.firstWhere((t) => t.id == gorev.id).status,
          TaskStatus.testing,
        );
        expect((await service.getTask(gorev.id)).status, TaskStatus.testing);
        final proje = await service.getProjectTasks(gorev.projectId);
        expect(
          proje.firstWhere((t) => t.id == gorev.id).status,
          TaskStatus.testing,
        );
      },
    );

    test('örnek veriyi değiştirmez, diğer görevler etkilenmez', () async {
      final gorevler = SampleData.tasks.where((t) => t.sprintId == 3).toList();
      final ilk = gorevler[0];
      final ikinci = gorevler[1];
      final yeni = ilk.status == TaskStatus.done
          ? TaskStatus.todo
          : TaskStatus.done;

      await service.updateStatus(ilk.id, yeni);

      expect(
        SampleData.tasks.firstWhere((t) => t.id == ilk.id).status,
        ilk.status,
      );
      expect((await service.getTask(ikinci.id)).status, ikinci.status);
    });

    test('olmayan görev için "Görev bulunamadı" fırlatır', () async {
      await expectLater(
        service.updateStatus(999999, TaskStatus.done),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('MockTaskService ekleme, düzenleme, silme', () {
    tearDown(MockTaskService.resetStatusOverrides);

    test(
      'eklenen görev sprintte ve projede görünür, id 10000den başlar',
      () async {
        final yeni = await service.createTask(
          1,
          title: '  Yeni görev  ',
          priority: TaskPriority.high,
          storyPoints: 5,
          assignedUserId: 'gozde',
          sprintId: 3,
        );

        expect(yeni.id, greaterThanOrEqualTo(10000));
        expect(yeni.title, 'Yeni görev');
        expect(yeni.status, TaskStatus.todo);
        expect(yeni.assignedUserName, 'Gözde Sarı');
        expect(
          (await service.getSprintTasks(3)).map((t) => t.id),
          contains(yeni.id),
        );
        expect((await service.getTask(yeni.id)).title, 'Yeni görev');
      },
    );

    test('sprint verilmezse görev backlogda başlar', () async {
      final yeni = await service.createTask(
        1,
        title: 'Backlog görevi',
        priority: TaskPriority.low,
      );

      final backlog = await service.getProjectTasks(1, backlogOnly: true);
      expect(backlog.map((t) => t.id), contains(yeni.id));
    });

    test('kurallara uymayan görev eklenmez', () async {
      await expectLater(
        service.createTask(1, title: '   ', priority: TaskPriority.low),
        throwsA(_apiException('Başlık boş olamaz', 400)),
      );
      await expectLater(
        service.createTask(
          1,
          title: 'X',
          priority: TaskPriority.low,
          storyPoints: 101,
        ),
        throwsA(_apiException('Story point 0 ile 100 arasında olmalı', 400)),
      );
      await expectLater(
        service.createTask(999, title: 'X', priority: TaskPriority.low),
        throwsA(_apiException('Proje bulunamadı', 404)),
      );
    });

    test('düzenleme durumu da değiştirir, sprint aynı kalır', () async {
      final ilk = SampleData.tasks.firstWhere((t) => t.sprintId == 3);
      await service.updateStatus(ilk.id, TaskStatus.done);

      final guncel = await service.updateTask(
        ilk.copyWith(title: 'Değişti', status: TaskStatus.testing),
      );

      expect(guncel.sprintId, ilk.sprintId);
      final okunan = await service.getTask(ilk.id);
      expect(okunan.title, 'Değişti');
      // Formdaki durum panodaki eski değişikliğin yerini alır.
      expect(okunan.status, TaskStatus.testing);
    });

    test('silinen görev hiçbir listede görünmez', () async {
      final ilk = SampleData.tasks.firstWhere((t) => t.sprintId == 3);

      await service.deleteTask(ilk.id);

      expect(
        (await service.getSprintTasks(3)).map((t) => t.id),
        isNot(contains(ilk.id)),
      );
      await expectLater(
        service.getTask(ilk.id),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
      await expectLater(
        service.deleteTask(ilk.id),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });

    test('resetStatusOverrides bütün değişiklikleri siler', () async {
      final yeni = await service.createTask(
        1,
        title: 'Geçici',
        priority: TaskPriority.low,
      );

      MockTaskService.resetStatusOverrides();

      await expectLater(
        service.getTask(yeni.id),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('MockTaskService.getMyTasks', () {
    tearDown(MockTaskService.resetStatusOverrides);

    test('yalnızca demo kullanıcının açık görevlerini sıralı döner', () async {
      final result = await service.getMyTasks();

      final beklenen =
          SampleData.tasks
              .where(
                (t) =>
                    t.assignedUserId == SampleData.demoUserId &&
                    t.status != TaskStatus.done,
              )
              .toList()
            ..sort(MockTaskService.compareMyTasks);
      expect(result, isNotEmpty);
      expect(result.map((t) => t.id), beklenen.map((t) => t.id));
      expect(
        result.every((t) => t.assignedUserId == SampleData.demoUserId),
        isTrue,
      );
    });

    test('sıralama: Yapılıyor, Test, Yapılacak, Bitti; sonra öncelik', () {
      Task gorev(int id, TaskStatus status, TaskPriority priority) => Task(
        id: id,
        projectId: 1,
        title: 'G$id',
        status: status,
        priority: priority,
        createdAt: DateTime(2026, 12, 1),
      );
      final liste = [
        gorev(1, TaskStatus.done, TaskPriority.critical),
        gorev(2, TaskStatus.todo, TaskPriority.low),
        gorev(3, TaskStatus.todo, TaskPriority.critical),
        gorev(4, TaskStatus.testing, TaskPriority.medium),
        gorev(5, TaskStatus.inProgress, TaskPriority.low),
      ]..sort(MockTaskService.compareMyTasks);

      expect(liste.map((t) => t.id), [5, 4, 3, 2, 1]);
    });

    test('openOnly false iken bitmiş görevler de gelir', () async {
      final ilk = (await service.getMyTasks()).first;
      await service.updateStatus(ilk.id, TaskStatus.done);

      expect(
        (await service.getMyTasks()).map((t) => t.id),
        isNot(contains(ilk.id)),
      );
      expect(
        (await service.getMyTasks(openOnly: false)).map((t) => t.id),
        contains(ilk.id),
      );
    });

    test('durum verilince openOnly yok sayılır', () async {
      final ilk = (await service.getMyTasks()).first;
      await service.updateStatus(ilk.id, TaskStatus.done);

      final bitenler = await service.getMyTasks(status: TaskStatus.done);
      expect(bitenler.map((t) => t.id), contains(ilk.id));
      expect(bitenler.every((t) => t.status == TaskStatus.done), isTrue);
    });

    test('projeye göre süzer, eklenen görev de görünür', () async {
      final yeni = await service.createTask(
        3,
        title: 'Bana atanan yeni görev',
        priority: TaskPriority.high,
        assignedUserId: SampleData.demoUserId,
      );

      final sonuc = await service.getMyTasks(projectId: 3);
      expect(sonuc.every((t) => t.projectId == 3), isTrue);
      expect(sonuc.map((t) => t.id), contains(yeni.id));
    });

    test('olmayan proje için "Proje bulunamadı" fırlatır', () async {
      await expectLater(
        service.getMyTasks(projectId: 999),
        throwsA(_apiException('Proje bulunamadı', 404)),
      );
    });
  });
}
