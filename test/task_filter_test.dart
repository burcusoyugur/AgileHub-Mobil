import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';

Task _gorev({
  String baslik = 'Giriş ekranı',
  String? aciklama,
  TaskStatus durum = TaskStatus.todo,
  TaskPriority oncelik = TaskPriority.medium,
  String? atanan,
  int? sprintId = 3,
}) => Task(
  id: 1,
  projectId: 1,
  sprintId: sprintId,
  title: baslik,
  description: aciklama,
  status: durum,
  priority: oncelik,
  assignedUserId: atanan,
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  group('isEmpty', () {
    test('varsayılan filtre boştur', () {
      expect(TaskFilter.none.isEmpty, isTrue);
      expect(const TaskFilter().isEmpty, isTrue);
    });

    test('boşluktan ibaret arama boş sayılır', () {
      expect(const TaskFilter(query: '   ').isEmpty, isTrue);
    });

    test('herhangi bir seçim filtreyi dolu yapar', () {
      expect(const TaskFilter(query: 'a').isEmpty, isFalse);
      expect(const TaskFilter(status: TaskStatus.done).isEmpty, isFalse);
      expect(const TaskFilter(priority: TaskPriority.high).isEmpty, isFalse);
      expect(const TaskFilter(assignedUserId: 'u1').isEmpty, isFalse);
      expect(const TaskFilter(backlogOnly: true).isEmpty, isFalse);
    });
  });

  group('copyWith', () {
    test('verilen alanı değiştirir, diğerlerini korur', () {
      const filtre = TaskFilter(query: 'giriş', status: TaskStatus.todo);

      final yeni = filtre.copyWith(priority: TaskPriority.high);

      expect(yeni.query, 'giriş');
      expect(yeni.status, TaskStatus.todo);
      expect(yeni.priority, TaskPriority.high);
    });

    test('clear bayrakları alanı null yapar', () {
      const filtre = TaskFilter(
        query: 'giriş',
        status: TaskStatus.todo,
        priority: TaskPriority.high,
        assignedUserId: 'u1',
      );

      final yeni = filtre.copyWith(
        clearQuery: true,
        clearStatus: true,
        clearPriority: true,
        clearAssignedUser: true,
      );

      expect(yeni, TaskFilter.none);
    });
  });

  group('toQueryParameters', () {
    test('boş filtre parametre yazmaz', () {
      expect(TaskFilter.none.toQueryParameters(), isEmpty);
      expect(const TaskFilter(query: '  ').toQueryParameters(), isEmpty);
    });

    test('arama kırpılır, enum\'lar apiValue ile yazılır', () {
      const filtre = TaskFilter(
        query: '  giriş ',
        status: TaskStatus.inProgress,
        priority: TaskPriority.high,
        assignedUserId: 'kullanici-1',
        backlogOnly: true,
      );

      expect(filtre.toQueryParameters(), {
        'arama': 'giriş',
        'durum': 'Yapiliyor',
        'oncelik': 'Yuksek',
        'atananKullaniciId': 'kullanici-1',
        'sadeceBacklog': 'true',
      });
    });
  });

  group('matches', () {
    test('boş filtre her göreve uyar', () {
      expect(TaskFilter.none.matches(_gorev()), isTrue);
    });

    test('arama başlıkta ve açıklamada, büyük/küçük harf duyarsız', () {
      expect(const TaskFilter(query: 'GİRİŞ').matches(_gorev()), isTrue);
      expect(
        const TaskFilter(query: 'jwt')
            .matches(_gorev(baslik: 'Oturum', aciklama: 'JWT ile giriş')),
        isTrue,
      );
      expect(
        const TaskFilter(query: 'api').matches(_gorev(baslik: 'API servisi')),
        isTrue,
      );
      expect(const TaskFilter(query: 'tema').matches(_gorev()), isFalse);
    });

    test('durum, öncelik ve atanan kişi birlikte uygulanır', () {
      const filtre = TaskFilter(
        status: TaskStatus.done,
        priority: TaskPriority.high,
        assignedUserId: 'u1',
      );

      expect(
        filtre.matches(
          _gorev(
            durum: TaskStatus.done,
            oncelik: TaskPriority.high,
            atanan: 'u1',
          ),
        ),
        isTrue,
      );
      expect(
        filtre.matches(
          _gorev(
            durum: TaskStatus.done,
            oncelik: TaskPriority.high,
            atanan: 'u2',
          ),
        ),
        isFalse,
      );
      expect(
        filtre.matches(
          _gorev(
            durum: TaskStatus.todo,
            oncelik: TaskPriority.high,
            atanan: 'u1',
          ),
        ),
        isFalse,
      );
    });

    test('backlogOnly yalnızca sprinte atanmamış görevlere uyar', () {
      const filtre = TaskFilter(backlogOnly: true);

      expect(filtre.matches(_gorev(sprintId: null)), isTrue);
      expect(filtre.matches(_gorev(sprintId: 3)), isFalse);
    });
  });
}
