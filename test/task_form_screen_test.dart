import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/models/project.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/models/user.dart';
import 'package:agilehub_mobil/screens/task_form_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/project_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';

const _members = [
  User(id: 'gozde', email: 'gozde@a.b', firstName: 'Gözde', lastName: 'Sarı'),
  User(id: 'erkim', email: 'erkim@a.b', firstName: 'Erkim', lastName: 'Ünsal'),
];

final _existing = Task(
  id: 7,
  projectId: 1,
  sprintId: 3,
  title: 'Mevcut görev',
  description: 'Eski açıklama',
  status: TaskStatus.inProgress,
  priority: TaskPriority.high,
  storyPoints: 5,
  assignedUserId: 'gozde',
  assignedUserName: 'Gözde Sarı',
  createdAt: DateTime(2026, 11, 20),
);

/// Formun yaptığı çağrıları kaydeden sahte görev servisi.
class _FakeTaskService implements TaskService {
  final created = <Map<String, Object?>>[];
  final updated = <Task>[];
  Object? saveError;

  @override
  Future<Task> getTask(int id) async {
    if (id != _existing.id) {
      throw const ApiException('Görev bulunamadı', statusCode: 404);
    }
    return _existing;
  }

  @override
  Future<Task> createTask(
    int projectId, {
    required String title,
    String? description,
    required TaskPriority priority,
    int? storyPoints,
    String? assignedUserId,
    int? sprintId,
  }) async {
    if (saveError != null) throw saveError!;
    created.add({
      'projectId': projectId,
      'title': title,
      'description': description,
      'priority': priority,
      'storyPoints': storyPoints,
      'assignedUserId': assignedUserId,
      'sprintId': sprintId,
    });
    return Task(
      id: 10000,
      projectId: projectId,
      sprintId: sprintId,
      title: title,
      status: TaskStatus.todo,
      priority: priority,
      createdAt: DateTime(2026, 12, 4),
    );
  }

  @override
  Future<Task> updateTask(Task task) async {
    if (saveError != null) throw saveError!;
    updated.add(task);
    return task;
  }

  @override
  Future<void> deleteTask(int taskId) => throw UnimplementedError();

  @override
  Future<List<Task>> getSprintTasks(int sprintId) => throw UnimplementedError();

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) => throw UnimplementedError();

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) =>
      throw UnimplementedError();

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) => throw UnimplementedError();
}

class _FakeProjectService implements ProjectService {
  @override
  Future<List<User>> getMembers(int projectId) async => _members;

  @override
  Future<List<Project>> getProjects() => throw UnimplementedError();

  @override
  Future<Project> getProject(int id) => throw UnimplementedError();
}

/// Formu verilen adreste açar; pano ve detay yerine basit metinler var.
Future<void> _pumpForm(
  WidgetTester tester,
  _FakeTaskService service, {
  String location = '/projects/1/task/new',
  Object? extra,
  ThemeData? theme,
}) async {
  final router = GoRouter(
    initialLocation: location,
    initialExtra: extra,
    routes: [
      GoRoute(
        path: '/projects/:projectId/board',
        builder: (context, state) =>
            Scaffold(body: Text('Pano (sprint ${state.extra})')),
      ),
      GoRoute(
        path: '/projects/:projectId/task/new',
        builder: (context, state) =>
            TaskFormScreen(projectId: state.pathParameters['projectId']!),
      ),
      GoRoute(
        path: '/projects/:projectId/task/:taskId',
        builder: (context, state) =>
            Scaffold(body: Text('Detay ${state.pathParameters['taskId']}')),
      ),
      GoRoute(
        path: '/projects/:projectId/task/:taskId/edit',
        builder: (context, state) => TaskFormScreen(
          projectId: state.pathParameters['projectId']!,
          taskId: state.pathParameters['taskId'],
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TaskService>.value(value: service),
        Provider<ProjectService>.value(value: _FakeProjectService()),
      ],
      child: MaterialApp.router(theme: theme, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label).first;

Future<void> _save(WidgetTester tester) async {
  // Düğme tamamen görünene kadar kaydır; ekranın kenarındaysa dokunma ıskalar.
  await tester.scrollUntilVisible(
    find.text('Kaydet'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kaydet'));
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String current, String option) async {
  await tester.ensureVisible(find.text(current).first);
  await tester.tap(find.text(current).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boş başlıkla kaydedilmez, doğrulama mesajı çıkar', (
    tester,
  ) async {
    final service = _FakeTaskService();
    await _pumpForm(tester, service);

    await tester.enterText(_field('Başlık *'), '   ');
    await _save(tester);

    expect(find.text('Başlık boş olamaz'), findsOneWidget);
    expect(service.created, isEmpty);
  });

  testWidgets('story point 101 olunca doğrulama mesajı çıkar', (tester) async {
    final service = _FakeTaskService();
    await _pumpForm(tester, service);

    await tester.enterText(_field('Başlık *'), 'Görev');
    await tester.enterText(_field('Story point'), '101');
    await _save(tester);

    expect(find.text('Story point 0 ile 100 arasında olmalı'), findsOneWidget);
    expect(service.created, isEmpty);
  });

  testWidgets('ekleme, girilen değerlerle createTask çağırır ve detaya gider', (
    tester,
  ) async {
    final service = _FakeTaskService();
    await _pumpForm(tester, service, extra: 3);

    // Eklemede durum alanı yok, "Bu sprinte ekle" varsayılan açık.
    expect(find.text('Durum'), findsNothing);
    expect(find.text('Bu sprinte ekle'), findsOneWidget);

    await tester.enterText(_field('Başlık *'), '  Yeni görev  ');
    await tester.enterText(_field('Açıklama'), 'Ayrıntılar');
    await tester.enterText(_field('Story point'), '5');
    await _choose(tester, 'Orta', 'Yüksek');
    await _choose(tester, 'Atanmamış', 'Gözde Sarı');
    await _save(tester);

    expect(service.created.single, {
      'projectId': 1,
      'title': 'Yeni görev',
      'description': 'Ayrıntılar',
      'priority': TaskPriority.high,
      'storyPoints': 5,
      'assignedUserId': 'gozde',
      'sprintId': 3,
    });
    expect(find.text('Detay 10000'), findsOneWidget);
    expect(find.text('Görev eklendi'), findsOneWidget);
  });

  testWidgets('"Bu sprinte ekle" kapatılınca görev backloga eklenir', (
    tester,
  ) async {
    final service = _FakeTaskService();
    await _pumpForm(tester, service, extra: 3);

    await tester.enterText(_field('Başlık *'), 'Backlog görevi');
    await tester.ensureVisible(find.text('Bu sprinte ekle'));
    await tester.tap(find.text('Bu sprinte ekle'));
    await tester.pump();
    await _save(tester);

    expect(service.created.single['sprintId'], isNull);
  });

  testWidgets('panodan açılmadıysa "Bu sprinte ekle" görünmez', (tester) async {
    await _pumpForm(tester, _FakeTaskService());

    expect(find.text('Bu sprinte ekle'), findsNothing);
  });

  testWidgets('düzenleme alanları doldurur ve updateTask çağırır', (
    tester,
  ) async {
    final service = _FakeTaskService();
    await _pumpForm(tester, service, location: '/projects/1/task/7/edit');

    expect(find.text('Görevi Düzenle'), findsOneWidget);
    expect(find.text('Mevcut görev'), findsOneWidget);
    expect(find.text('Eski açıklama'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Yüksek'), findsOneWidget);
    expect(find.text('Yapılıyor'), findsOneWidget);
    expect(find.text('Gözde Sarı'), findsOneWidget);
    expect(find.text('Bu sprinte ekle'), findsNothing);

    await tester.enterText(_field('Başlık *'), 'Yeni başlık');
    await _choose(tester, 'Yapılıyor', 'Test');
    await _save(tester);

    final task = service.updated.single;
    expect(task.id, 7);
    expect(task.title, 'Yeni başlık');
    expect(task.status, TaskStatus.testing);
    expect(task.sprintId, 3);
    expect(find.text('Detay 7'), findsOneWidget);
    expect(find.text('Görev güncellendi'), findsOneWidget);
  });

  testWidgets('olmayan görev düzenlenmek istenince hata görünür', (
    tester,
  ) async {
    await _pumpForm(
      tester,
      _FakeTaskService(),
      location: '/projects/1/task/999/edit',
    );

    expect(find.text('Görev bulunamadı'), findsOneWidget);
    expect(find.text('Kaydet'), findsNothing);
  });

  testWidgets('değişiklik yokken geri, doğrudan panoya döner', (tester) async {
    await _pumpForm(tester, _FakeTaskService(), extra: 3);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Pano (sprint 3)'), findsOneWidget);
  });

  testWidgets('değişiklik varken geri, önce uyarı gösterir', (tester) async {
    await _pumpForm(tester, _FakeTaskService(), extra: 3);
    await tester.enterText(_field('Başlık *'), 'Yarım kalan');
    await tester.pump();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Kaydedilmemiş değişiklikler var. Çıkmak istiyor musun?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Görev Ekle'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();
    expect(find.text('Pano (sprint 3)'), findsOneWidget);
  });

  testWidgets('Android geri tuşu, değişiklik yokken panoya döner', (
    tester,
  ) async {
    await _pumpForm(tester, _FakeTaskService(), extra: 3);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Pano (sprint 3)'), findsOneWidget);
  });

  testWidgets('Android geri tuşu, değişiklik varken önce uyarı gösterir', (
    tester,
  ) async {
    await _pumpForm(tester, _FakeTaskService(), extra: 3);
    await tester.enterText(_field('Başlık *'), 'Yarım kalan');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.text('Kaydedilmemiş değişiklikler var. Çıkmak istiyor musun?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Görev Ekle'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();
    expect(find.text('Pano (sprint 3)'), findsOneWidget);
  });

  testWidgets('sunucu hatasında mesaj çıkar, formda kalınır', (tester) async {
    final service = _FakeTaskService()
      ..saveError = const ApiException('Başlık zorunludur.', statusCode: 400);
    await _pumpForm(tester, service);

    await tester.enterText(_field('Başlık *'), 'Görev');
    await _save(tester);

    expect(find.text('Başlık zorunludur.'), findsOneWidget);
    expect(find.text('Görev Ekle'), findsOneWidget);
    // Düğme tekrar kullanılabilir.
    final button = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Kaydet'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('360 dp genişlikte taşma olmaz', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await _pumpForm(
      tester,
      _FakeTaskService(),
      location: '/projects/1/task/7/edit',
    );
    await tester.enterText(
      _field('Başlık *'),
      'Çok uzun bir görev başlığı ' * 6,
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('en büyük yazı boyutunda (2.0) düzenleme formu taşmaz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // Öncelik ve Durum açılır listeleri isExpanded olmadan taşıyordu.
    await _pumpForm(
      tester,
      _FakeTaskService(),
      location: '/projects/1/task/7/edit',
      // Taşma uygulamanın koyu temasındaki alan ölçüleriyle ortaya çıkıyordu.
      theme: AppTheme.dark,
    );
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Kaydet'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
