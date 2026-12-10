import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/models/project.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/models/user.dart';
import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/screens/project_tasks_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/project_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';
import 'package:agilehub_mobil/widgets/task_card.dart';

const _ben = User(
  id: 'ben',
  email: 'erkim@agilehub.local',
  firstName: 'Erkim',
  lastName: 'Ünsal',
);
const _esra = User(
  id: 'esra',
  email: 'esra@agilehub.local',
  firstName: 'Esra',
  lastName: 'Topaktaş',
);

class _FakeAuth extends AuthProvider {
  @override
  User? get currentUser => _ben;
}

Task _gorev(
  int id,
  String baslik, {
  TaskStatus durum = TaskStatus.todo,
  TaskPriority oncelik = TaskPriority.medium,
  String? atanan,
  int? sprintId = 3,
  int? puan = 3,
}) => Task(
  id: id,
  projectId: 1,
  sprintId: sprintId,
  title: baslik,
  status: durum,
  priority: oncelik,
  storyPoints: puan,
  assignedUserId: atanan,
  assignedUserName: atanan == null ? null : 'Kişi $atanan',
  createdAt: DateTime(2026, 12, 1),
);

final _gorevler = [
  _gorev(1, 'Giriş ekranı', oncelik: TaskPriority.high, atanan: 'ben'),
  _gorev(2, 'Tema renkleri', durum: TaskStatus.inProgress, atanan: 'esra'),
  _gorev(3, 'Giriş testleri', durum: TaskStatus.testing, puan: 5),
  _gorev(4, 'Backlog görevi', sprintId: null, puan: null),
];

/// Gelen filtreleri kaydeden ve onları [TaskFilter.matches] ile uygulayan
/// görev servisi.
class _FakeTaskService implements TaskService {
  final List<Task> tasks;
  final List<TaskFilter> filters = [];
  ApiException? error;

  _FakeTaskService(List<Task> tasks) : tasks = List.of(tasks);

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) async {
    filters.add(filter);
    if (error != null) throw error!;
    return tasks.where(filter.matches).toList();
  }

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) async {
    final i = tasks.indexWhere((t) => t.id == taskId);
    return tasks[i] = tasks[i].copyWith(status: status);
  }

  @override
  Future<List<Task>> getSprintTasks(int sprintId) => throw UnimplementedError();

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

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) => throw UnimplementedError();
}

class _FakeProjectService implements ProjectService {
  @override
  Future<List<User>> getMembers(int projectId) async => const [_ben, _esra];

  @override
  Future<List<Project>> getProjects() => throw UnimplementedError();

  @override
  Future<Project> getProject(int id) => throw UnimplementedError();
}

void _set360(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  _FakeTaskService service, {
  ThemeData? theme,
}) async {
  _set360(tester);

  final router = GoRouter(
    initialLocation: '/projects/1/tasks',
    routes: [
      GoRoute(
        path: '/projects/:projectId',
        builder: (context, state) => const Text('Proje detay ekranı'),
        routes: [
          GoRoute(
            path: 'tasks',
            builder: (context, state) => ProjectTasksScreen(
              projectId: state.pathParameters['projectId']!,
            ),
          ),
          GoRoute(
            path: 'task/:taskId',
            builder: (context, state) =>
                Text('Görev detayı ${state.pathParameters['taskId']}'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TaskService>.value(value: service),
        Provider<ProjectService>.value(value: _FakeProjectService()),
        ChangeNotifierProvider<AuthProvider>(create: (_) => _FakeAuth()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: theme ?? AppTheme.light,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Arama kutusuna yazar ve bekleme süresinin dolmasını sağlar.
Future<void> _ara(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(ProjectTasksScreen.searchDelay);
  await tester.pumpAndSettle();
}

/// Çipe dokunur ve açılan penceredeki seçeneği seçer.
Future<void> _sec(WidgetTester tester, String chip, String option) async {
  await tester.ensureVisible(find.text(chip));
  await tester.tap(find.text(chip));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, option));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bütün görevleri, sayıyı ve SP toplamını gösterir', (
    tester,
  ) async {
    final service = _FakeTaskService(_gorevler);
    await _pump(tester, service);

    expect(find.byType(TaskCard), findsNWidgets(4));
    expect(find.text('4 görev · 11 SP'), findsOneWidget);
    expect(service.filters.single, TaskFilter.none);
  });

  testWidgets('arama bekleme süresinden sonra servise gider', (tester) async {
    final service = _FakeTaskService(_gorevler);
    await _pump(tester, service);

    await tester.enterText(find.byType(TextField), 'giriş');
    await tester.pump(const Duration(milliseconds: 100));
    // Yazarken hemen istek atılmaz.
    expect(service.filters, hasLength(1));

    await tester.pump(ProjectTasksScreen.searchDelay);
    await tester.pumpAndSettle();

    expect(service.filters.last.query, 'giriş');
    expect(find.byType(TaskCard), findsNWidgets(2));
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Giriş testleri'), findsOneWidget);

    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();

    expect(service.filters.last, TaskFilter.none);
    expect(find.byType(TaskCard), findsNWidgets(4));
  });

  testWidgets('çipler servisi doğru filtreyle çağırır', (tester) async {
    final service = _FakeTaskService(_gorevler);
    await _pump(tester, service);

    await _sec(tester, 'Öncelik', 'Yüksek');
    expect(service.filters.last, const TaskFilter(priority: TaskPriority.high));
    expect(find.text('Öncelik: Yüksek'), findsOneWidget);
    expect(find.byType(TaskCard), findsOneWidget);

    await _sec(tester, 'Öncelik: Yüksek', 'Tümü');
    await _sec(tester, 'Durum', 'Test');
    expect(service.filters.last, const TaskFilter(status: TaskStatus.testing));
    expect(find.text('Giriş testleri'), findsOneWidget);

    await _sec(tester, 'Durum: Test', 'Tümü');
    await _sec(tester, 'Atanan', 'Bana atananlar');
    expect(service.filters.last, const TaskFilter(assignedUserId: 'ben'));
    expect(find.text('Atanan: Bana atananlar'), findsOneWidget);

    await _sec(tester, 'Atanan: Bana atananlar', 'Esra Topaktaş');
    expect(service.filters.last, const TaskFilter(assignedUserId: 'esra'));
    expect(find.text('Tema renkleri'), findsOneWidget);

    // Dar ekranda "Temizle" çiplerin sonunda, kaydırınca görünür.
    await tester.ensureVisible(find.text('Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Temizle'));
    await tester.pumpAndSettle();
    expect(service.filters.last, TaskFilter.none);
    expect(find.text('Temizle'), findsNothing);

    await tester.ensureVisible(find.text('Yalnızca backlog'));
    await tester.tap(find.text('Yalnızca backlog'));
    await tester.pumpAndSettle();
    expect(service.filters.last, const TaskFilter(backlogOnly: true));
    expect(find.text('Backlog görevi'), findsOneWidget);
    expect(find.byType(TaskCard), findsOneWidget);
  });

  testWidgets('filtreli boş durumda filtreler temizlenebilir', (tester) async {
    final service = _FakeTaskService(_gorevler);
    await _pump(tester, service);

    await _ara(tester, 'hiçbir görevde olmayan');

    expect(find.text('Filtrelerle eşleşen görev yok.'), findsOneWidget);
    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();

    expect(service.filters.last, TaskFilter.none);
    expect(find.byType(TaskCard), findsNWidgets(4));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('filtresiz boş projede görev yok mesajı', (tester) async {
    await _pump(tester, _FakeTaskService(const []));

    expect(find.text('Bu projede henüz görev yok.'), findsOneWidget);
    expect(find.text('Filtreleri temizle'), findsNothing);
  });

  testWidgets('ilk yükleme hatası "Tekrar dene" ile düzelir', (tester) async {
    final service = _FakeTaskService(_gorevler)
      ..error = const ApiException(
        'Bu kayda erişim yetkin yok',
        statusCode: 403,
      );
    await _pump(tester, service);

    expect(find.text('Bu kayda erişim yetkin yok'), findsOneWidget);

    service.error = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.byType(TaskCard), findsNWidgets(4));
  });

  testWidgets('durum filtresindeyken durumu değişen görev listeden düşer', (
    tester,
  ) async {
    final service = _FakeTaskService(_gorevler);
    await _pump(tester, service);
    await _sec(tester, 'Durum', 'Test');
    expect(find.text('Giriş testleri'), findsOneWidget);

    await tester.tap(find.byTooltip('Durumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Bitti'));
    await tester.pumpAndSettle();

    expect(find.text('Giriş testleri'), findsNothing);
    expect(service.tasks.firstWhere((t) => t.id == 3).status, TaskStatus.done);
  });

  testWidgets('karta dokununca görev detayına gider', (tester) async {
    await _pump(tester, _FakeTaskService(_gorevler));

    await tester.tap(find.text('Tema renkleri'));
    await tester.pumpAndSettle();

    expect(find.text('Görev detayı 2'), findsOneWidget);
  });

  testWidgets('geri düğmesi proje detayına döner', (tester) async {
    await _pump(tester, _FakeTaskService(_gorevler));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Proje detay ekranı'), findsOneWidget);
  });

  testWidgets('360 dp ve koyu temada filtreler seçiliyken taşma olmaz', (
    tester,
  ) async {
    await _pump(tester, _FakeTaskService(_gorevler), theme: AppTheme.dark);
    await _sec(tester, 'Atanan', 'Esra Topaktaş');
    await _sec(tester, 'Öncelik', 'Kritik');

    expect(tester.takeException(), isNull);
    expect(find.text('Filtrelerle eşleşen görev yok.'), findsOneWidget);
  });
}
