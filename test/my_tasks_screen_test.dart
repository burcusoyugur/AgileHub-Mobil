import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/models/project.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/models/user.dart';
import 'package:agilehub_mobil/screens/my_tasks_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/project_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';

Task _task(
  int id,
  int projectId,
  TaskStatus status, {
  int storyPoints = 3,
  String? title,
}) => Task(
  id: id,
  projectId: projectId,
  sprintId: 3,
  title: title ?? 'Görev $id',
  status: status,
  priority: TaskPriority.medium,
  storyPoints: storyPoints,
  assignedUserId: 'demo-kullanici',
  assignedUserName: 'Demo Kullanıcı',
  createdAt: DateTime(2026, 12, 1),
);

final _projects = [
  Project(
    id: 1,
    name: 'AgileHub Mobil',
    createdAt: DateTime(2026, 10, 1),
    createdByUserId: 'admin',
  ),
  Project(
    id: 2,
    name: 'AgileHub Web',
    createdAt: DateTime(2026, 10, 1),
    createdByUserId: 'admin',
  ),
];

/// `getMyTasks` çağrılarını kaydeden sahte görev servisi. Sunucu gibi
/// filtreyi kendisi uygular.
class _FakeTaskService implements TaskService {
  final List<Task> tasks;
  final calls = <({TaskStatus? status, int? projectId, bool openOnly})>[];
  Object? listError;
  Object? updateError;

  _FakeTaskService(this.tasks);

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) async {
    calls.add((status: status, projectId: projectId, openOnly: openOnly));
    if (listError != null) throw listError!;
    return tasks.where((t) {
      if (projectId != null && t.projectId != projectId) return false;
      if (status != null) return t.status == status;
      return !openOnly || t.status != TaskStatus.done;
    }).toList();
  }

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) async {
    if (updateError != null) throw updateError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    return tasks[i] = tasks[i].copyWith(status: status);
  }

  @override
  Future<List<Task>> getSprintTasks(int sprintId) => throw UnimplementedError();

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) => throw UnimplementedError();

  @override
  Future<Task> getTask(int id) => throw UnimplementedError();

  @override
  Future<Task> createTask(
    int projectId, {
    required String title,
    String? description,
    required TaskPriority priority,
    int? storyPoints,
    String? assignedUserId,
    int? sprintId,
  }) => throw UnimplementedError();

  @override
  Future<Task> updateTask(Task task) => throw UnimplementedError();

  @override
  Future<void> deleteTask(int taskId) => throw UnimplementedError();
}

class _FakeProjectService implements ProjectService {
  @override
  Future<List<Project>> getProjects() async => _projects;

  @override
  Future<Project> getProject(int id) => throw UnimplementedError();

  @override
  Future<List<User>> getMembers(int projectId) => throw UnimplementedError();
}

Future<void> _pumpMyTasks(WidgetTester tester, _FakeTaskService service) async {
  final router = GoRouter(
    initialLocation: '/my-tasks',
    routes: [
      GoRoute(
        path: '/my-tasks',
        builder: (context, state) => const MyTasksScreen(),
      ),
      GoRoute(
        path: '/projects',
        builder: (context, state) => const Scaffold(body: Text('Projelerim')),
      ),
      GoRoute(
        path: '/projects/:projectId/task/:taskId',
        builder: (context, state) => Scaffold(
          body: Text(
            'Detay ${state.pathParameters['projectId']}/'
            '${state.pathParameters['taskId']}',
          ),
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
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('açık görevleri projeye göre gruplar, başlıkta sayı ve SP', (
    tester,
  ) async {
    final service = _FakeTaskService([
      _task(1, 2, TaskStatus.inProgress, storyPoints: 3),
      _task(2, 1, TaskStatus.inProgress, storyPoints: 5),
      _task(3, 1, TaskStatus.todo, storyPoints: 3),
      _task(4, 1, TaskStatus.done, storyPoints: 8),
    ]);
    await _pumpMyTasks(tester, service);

    expect(service.calls.single, (
      status: null,
      projectId: null,
      openOnly: true,
    ));
    expect(find.text('AgileHub Mobil'), findsOneWidget);
    expect(find.text('2 görev · 8 SP'), findsOneWidget);
    expect(find.text('AgileHub Web'), findsOneWidget);
    expect(find.text('1 görev · 3 SP'), findsOneWidget);
    // Bitmiş görev "Açık" filtresinde yok.
    expect(find.text('Görev 4'), findsNothing);

    // Gruplar proje adına göre sıralı: Mobil, Web'den önce.
    expect(
      tester.getTopLeft(find.text('AgileHub Mobil')).dy,
      lessThan(tester.getTopLeft(find.text('AgileHub Web')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Görev 3')).dy,
      lessThan(tester.getTopLeft(find.text('AgileHub Web')).dy),
    );
  });

  testWidgets('çip değişince servis doğru parametreyle çağrılır', (
    tester,
  ) async {
    final service = _FakeTaskService([_task(4, 1, TaskStatus.done)]);
    await _pumpMyTasks(tester, service);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Bitti'));
    await tester.pumpAndSettle();
    expect(service.calls.last.status, TaskStatus.done);
    expect(find.text('Görev 4'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Tümü'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tümü'));
    await tester.pumpAndSettle();
    expect(service.calls.last, (
      status: null,
      projectId: null,
      openOnly: false,
    ));
  });

  testWidgets('proje seçilince yalnızca o projenin görevleri istenir', (
    tester,
  ) async {
    final service = _FakeTaskService([
      _task(1, 1, TaskStatus.todo),
      _task(2, 2, TaskStatus.todo),
    ]);
    await _pumpMyTasks(tester, service);

    await tester.tap(find.text('Bütün projeler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AgileHub Web').last);
    await tester.pumpAndSettle();

    expect(service.calls.last.projectId, 2);
    expect(find.text('Görev 2'), findsOneWidget);
    expect(find.text('Görev 1'), findsNothing);
  });

  testWidgets('boş listede filtreye göre mesaj gösterir', (tester) async {
    final service = _FakeTaskService([]);
    await _pumpMyTasks(tester, service);

    expect(find.text('Sana atanmış açık görev yok.'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Test'));
    await tester.pumpAndSettle();
    expect(find.text('Bu filtreyle eşleşen görev yok.'), findsOneWidget);
  });

  testWidgets('"Açık" filtresinde Bitti yapılan görev listeden düşer', (
    tester,
  ) async {
    final service = _FakeTaskService([
      _task(1, 1, TaskStatus.inProgress, title: 'Biten görev'),
      _task(2, 1, TaskStatus.todo),
    ]);
    await _pumpMyTasks(tester, service);

    await tester.tap(find.byTooltip('Durumu değiştir').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bitti').last);
    await tester.pumpAndSettle();

    expect(find.text('Biten görev'), findsNothing);
    expect(find.text('Görev 2'), findsOneWidget);
    expect(find.text('1 görev · 3 SP'), findsOneWidget);
  });

  testWidgets('durum değişikliği başarısız olursa görev geri gelir', (
    tester,
  ) async {
    final service = _FakeTaskService([
      _task(1, 1, TaskStatus.inProgress, title: 'Kalan görev'),
    ])..updateError = const ApiException('Sunucuya ulaşılamadı');
    await _pumpMyTasks(tester, service);

    await tester.tap(find.byTooltip('Durumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bitti').last);
    await tester.pumpAndSettle();

    expect(find.text('Kalan görev'), findsOneWidget);
    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
  });

  testWidgets('karta dokununca görev detayına gider', (tester) async {
    final service = _FakeTaskService([_task(7, 2, TaskStatus.todo)]);
    await _pumpMyTasks(tester, service);

    await tester.tap(find.text('Görev 7'));
    await tester.pumpAndSettle();

    expect(find.text('Detay 2/7'), findsOneWidget);
  });

  testWidgets('hata gösterir, tekrar deneyince yükler', (tester) async {
    final service = _FakeTaskService([_task(1, 1, TaskStatus.todo)])
      ..listError = const ApiException('Sunucuya ulaşılamadı');
    await _pumpMyTasks(tester, service);

    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);

    service.listError = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Görev 1'), findsOneWidget);
  });

  testWidgets('geri düğmesi Projelerim\'e döner', (tester) async {
    await _pumpMyTasks(tester, _FakeTaskService([]));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Projelerim'), findsOneWidget);
  });

  testWidgets('360 dp genişlikte taşma olmaz', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await _pumpMyTasks(
      tester,
      _FakeTaskService([
        _task(
          1,
          1,
          TaskStatus.inProgress,
          title: 'Çok uzun görev başlığı ' * 5,
        ),
        _task(2, 2, TaskStatus.testing),
      ]),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('en büyük yazı boyutunda (2.0) grup başlığı taşmaz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pumpMyTasks(
      tester,
      _FakeTaskService([
        _task(1, 1, TaskStatus.inProgress, storyPoints: 13),
        _task(2, 1, TaskStatus.testing, storyPoints: 8),
      ]),
    );

    // Sayılar satırın yarısını geçmez, gerekirse iki satıra iner.
    expect(tester.takeException(), isNull);
    expect(find.text('2 görev · 21 SP'), findsOneWidget);
  });
}
