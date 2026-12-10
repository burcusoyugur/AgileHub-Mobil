import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/screens/task_board_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/mock_sprint_service.dart';
import 'package:agilehub_mobil/services/sprint_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';
import 'package:agilehub_mobil/widgets/sprint_picker.dart';
import 'package:agilehub_mobil/widgets/task_card.dart';

Task _gorev(
  int id,
  String baslik,
  TaskStatus durum, {
  int? sprintId = 3,
  TaskPriority oncelik = TaskPriority.medium,
  int? puan = 3,
}) => Task(
  id: id,
  projectId: 1,
  sprintId: sprintId,
  title: baslik,
  status: durum,
  priority: oncelik,
  storyPoints: puan,
  createdAt: DateTime(2026, 11, 5),
);

/// Ekran testleri örnek verideki görev listesinden bağımsız kalsın diye
/// kendi listesiyle çalışan görev servisi.
class _FakeTaskService implements TaskService {
  final List<Task> tasks;
  int sprintCalls = 0;

  /// Doluysa her çağrıda bu hata fırlatılır.
  ApiException? error;

  /// [updateStatus] çağrıları; hata ve gecikme testlerde ayarlanır.
  final List<(int, TaskStatus)> updates = [];
  ApiException? updateError;
  Duration updateDelay = Duration.zero;

  /// Servis listeyi güncellediği için testin verdiği liste kopyalanır.
  _FakeTaskService(List<Task> tasks) : tasks = List.of(tasks);

  @override
  Future<List<Task>> getSprintTasks(int sprintId) async {
    sprintCalls++;
    if (error != null) throw error!;
    return tasks.where((t) => t.sprintId == sprintId).toList();
  }

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) => throw UnimplementedError();

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) async {
    updates.add((taskId, status));
    await Future<void>.delayed(updateDelay);
    if (updateError != null) throw updateError!;
    final i = tasks.indexWhere((t) => t.id == taskId);
    return tasks[i] = tasks[i].copyWith(status: status);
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
  }) => throw UnimplementedError();

  @override
  Future<Task> updateTask(Task task) => throw UnimplementedError();

  @override
  Future<void> deleteTask(int taskId) => throw UnimplementedError();

  @override
  Future<Task> getTask(int id) => throw UnimplementedError();

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) => throw UnimplementedError();
}

final _gorevler = [
  _gorev(1, 'Giriş ekranı', TaskStatus.todo),
  _gorev(2, 'Tema renkleri', TaskStatus.inProgress, oncelik: TaskPriority.high),
  _gorev(3, 'Model testleri', TaskStatus.inProgress),
  _gorev(4, 'Router', TaskStatus.testing),
  _gorev(5, 'İskelet', TaskStatus.done),
  // Başka sprinte ait; panoda görünmemeli.
  _gorev(6, 'Eski sprint görevi', TaskStatus.done, sprintId: 2),
  // Backlog görevi; panoda görünmemeli.
  _gorev(7, 'Backlog görevi', TaskStatus.todo, sprintId: null),
];

void _set360(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpBoard(
  WidgetTester tester, {
  required String projectId,
  int? sprintId,
  _FakeTaskService? taskService,
  Duration sprintDelay = Duration.zero,
  bool settle = true,
}) async {
  _set360(tester);

  final router = GoRouter(
    initialLocation: '/projects/$projectId/board',
    initialExtra: sprintId,
    routes: [
      GoRoute(
        path: '/projects/:projectId',
        builder: (context, state) => const Text('Proje detay ekranı'),
        routes: [
          GoRoute(
            path: 'board',
            builder: (context, state) =>
                TaskBoardScreen(projectId: state.pathParameters['projectId']!),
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
        Provider<SprintService>.value(
          value: MockSprintService(delay: sprintDelay),
        ),
        Provider<TaskService>.value(
          value: taskService ?? _FakeTaskService(_gorevler),
        ),
      ],
      // Uygulama her zaman koyu temada açıldığı için testler de öyle.
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

/// Kartın durum düğmesinden [yeniDurum] seçer.
Future<void> _changeStatus(
  WidgetTester tester,
  String baslik,
  String yeniDurum,
) async {
  await tester.tap(
    find.descendant(
      of: find.widgetWithText(TaskCard, baslik),
      matching: find.byTooltip('Durumu değiştir'),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, yeniDurum));
}

/// App bar'daki seçiciden [ad] adlı sprinti seçer.
Future<void> _selectSprint(WidgetTester tester, String ad) async {
  await tester.tap(find.byType(SprintPicker));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, ad));
  await tester.pumpAndSettle();
}

/// App bar'da seçili görünen sprintin adı [ad] mı?
Finder _selectedSprint(String ad) =>
    find.descendant(of: find.byType(SprintPicker), matching: find.text(ad));

Future<void> _openTab(WidgetTester tester, String label) async {
  final tab = find.widgetWithText(Tab, label);
  // Sekmeler yatay kaydırılıyor; sondakiler ekran dışında kalabilir.
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sprintId verilmezse projenin aktif sprintinin görevleri '
      'doğru sekmelerde görünür', (tester) async {
    await _pumpBoard(tester, projectId: '1');

    // Aktif sprint 3: 1 yapılacak, 2 yapılıyor, 1 test, 1 bitti.
    expect(find.text('Yapılacak (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Yapılıyor (2 · 6 SP)'), findsOneWidget);
    expect(find.text('Test (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Bitti (1 · 3 SP)'), findsOneWidget);

    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Backlog görevi'), findsNothing);

    await _openTab(tester, 'Yapılıyor (2 · 6 SP)');
    expect(find.text('Tema renkleri'), findsOneWidget);
    expect(find.text('Model testleri'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsNothing);

    await _openTab(tester, 'Test (1 · 3 SP)');
    expect(find.text('Router'), findsOneWidget);

    await _openTab(tester, 'Bitti (1 · 3 SP)');
    expect(find.text('İskelet'), findsOneWidget);
    expect(find.text('Eski sprint görevi'), findsNothing);
  });

  testWidgets('extra ile gelen sprintId aktif sprintin önüne geçer', (
    tester,
  ) async {
    // Sprint 2 (tamamlanmış) panoda açılır.
    await _pumpBoard(tester, projectId: '1', sprintId: 2);

    expect(find.text('Bitti (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Yapılacak (0 · 0 SP)'), findsOneWidget);

    await _openTab(tester, 'Bitti (1 · 3 SP)');
    expect(find.text('Eski sprint görevi'), findsOneWidget);
    expect(find.text('İskelet'), findsNothing);
  });

  testWidgets('projede sprint yoksa boş durum gösterilir', (tester) async {
    final servis = _FakeTaskService(_gorevler);
    // Proje 3'ün hiç sprinti yok.
    await _pumpBoard(tester, projectId: '3', taskService: servis);

    expect(find.text('Bu projede sprint yok'), findsOneWidget);
    expect(_selectedSprint('Sprint yok'), findsOneWidget);
    expect(find.text('Yapılacak (0 · 0 SP)'), findsOneWidget);
    expect(servis.sprintCalls, 0);
  });

  testWidgets('hata olursa ErrorView ve Tekrar dene ile yeniden yüklenir', (
    tester,
  ) async {
    final servis = _FakeTaskService(_gorevler)
      ..error = const ApiException('Sunucuya ulaşılamadı');
    await _pumpBoard(tester, projectId: '1', taskService: servis);

    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsNothing);

    servis.error = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Sunucuya ulaşılamadı'), findsNothing);
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(servis.sprintCalls, 2);
  });

  testWidgets('yüklenirken bekleme göstergesi çıkar', (tester) async {
    await _pumpBoard(
      tester,
      projectId: '1',
      sprintDelay: const Duration(seconds: 1),
      settle: false,
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Giriş ekranı'), findsOneWidget);
  });

  testWidgets('aşağı çekince görevler yeniden yüklenir', (tester) async {
    final servis = _FakeTaskService(_gorevler);
    await _pumpBoard(tester, projectId: '1', taskService: servis);
    expect(servis.sprintCalls, 1);

    await tester.fling(find.text('Giriş ekranı'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(servis.sprintCalls, 2);
    expect(find.text('Giriş ekranı'), findsOneWidget);
  });

  testWidgets('sekme toplamında story pointi olmayan görev 0 sayılır', (
    tester,
  ) async {
    final servis = _FakeTaskService([
      _gorev(1, 'Puanlı', TaskStatus.todo, puan: 5),
      _gorev(2, 'Puansız', TaskStatus.todo, puan: null),
    ]);
    await _pumpBoard(tester, projectId: '1', taskService: servis);

    expect(find.text('Yapılacak (2 · 5 SP)'), findsOneWidget);
    expect(find.text('Test (0 · 0 SP)'), findsOneWidget);
  });

  testWidgets('boş sekmede boş durum gösterilir ve aşağı çekince yenilenir', (
    tester,
  ) async {
    final servis = _FakeTaskService([
      _gorev(1, 'Giriş ekranı', TaskStatus.todo),
    ]);
    await _pumpBoard(tester, projectId: '1', taskService: servis);

    await _openTab(tester, 'Test (0 · 0 SP)');
    expect(find.text('Bu sütunda görev yok'), findsOneWidget);

    await tester.fling(
      find.text('Bu sütunda görev yok'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(servis.sprintCalls, 2);
    expect(find.text('Bu sütunda görev yok'), findsOneWidget);
  });

  testWidgets('yenilemeden sonra seçili sekme korunur', (tester) async {
    final servis = _FakeTaskService(_gorevler);
    await _pumpBoard(tester, projectId: '1', taskService: servis);
    await _openTab(tester, 'Test (1 · 3 SP)');

    // Yenileme sırasında sunucuda yeni bir görev oluşmuş olsun.
    servis.tasks.add(_gorev(8, 'Yeni test görevi', TaskStatus.testing));
    await tester.fling(find.text('Router'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Test (2 · 6 SP)'), findsOneWidget);
    expect(find.text('Yeni test görevi'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsNothing);
  });

  testWidgets('durum değişince görev diğer sekmeye geçer ve seçili sekme '
      'korunur', (tester) async {
    final servis = _FakeTaskService(_gorevler);
    await _pumpBoard(tester, projectId: '1', taskService: servis);
    await _openTab(tester, 'Yapılıyor (2 · 6 SP)');

    await _changeStatus(tester, 'Tema renkleri', 'Test');
    await tester.pumpAndSettle();

    expect(servis.updates, [(2, TaskStatus.testing)]);
    expect(find.text('Yapılıyor (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Test (2 · 6 SP)'), findsOneWidget);
    expect(find.text("Görev 'Test' sütununa taşındı"), findsOneWidget);
    // Hâlâ "Yapılıyor" sekmesindeyiz.
    expect(find.text('Model testleri'), findsOneWidget);
    expect(find.text('Tema renkleri'), findsNothing);

    await _openTab(tester, 'Test (2 · 6 SP)');
    expect(find.text('Tema renkleri'), findsOneWidget);
    // Yeniden yükleme yapılmadan, listedeki görev değiştirildi.
    expect(servis.sprintCalls, 1);
  });

  testWidgets('kart sunucuyu beklemeden taşınır, hata olursa geri döner', (
    tester,
  ) async {
    final servis = _FakeTaskService(_gorevler)
      ..updateDelay = const Duration(seconds: 2)
      ..updateError = const ApiException('Sunucuya ulaşılamadı');
    await _pumpBoard(tester, projectId: '1', taskService: servis);

    await _changeStatus(tester, 'Giriş ekranı', 'Bitti');
    await tester.pump();

    expect(find.text('Yapılacak (0 · 0 SP)'), findsOneWidget);
    expect(find.text('Bitti (2 · 6 SP)'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Yapılacak (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Bitti (1 · 3 SP)'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
  });

  testWidgets('karta dokununca görev detayı açılır', (tester) async {
    await _pumpBoard(tester, projectId: '1');

    await tester.tap(find.text('Giriş ekranı'));
    await tester.pumpAndSettle();

    expect(find.text('Görev detayı 1'), findsOneWidget);
  });

  testWidgets('sprint değişince görevler o sprintten yüklenir, seçili sekme '
      've sprint korunur', (tester) async {
    final servis = _FakeTaskService(_gorevler);
    await _pumpBoard(tester, projectId: '1', taskService: servis);
    expect(_selectedSprint('Sprint 3'), findsOneWidget);
    await _openTab(tester, 'Bitti (1 · 3 SP)');

    await _selectSprint(tester, 'Sprint 2');

    expect(_selectedSprint('Sprint 2'), findsOneWidget);
    expect(find.text('Eski sprint görevi'), findsOneWidget);
    expect(find.text('İskelet'), findsNothing);
    expect(find.text('Yapılacak (0 · 0 SP)'), findsOneWidget);
    expect(servis.sprintCalls, 2);

    // Yenileme aktif sprinte geri dönmez.
    await tester.fling(
      find.text('Eski sprint görevi'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(servis.sprintCalls, 3);
    expect(_selectedSprint('Sprint 2'), findsOneWidget);
    expect(find.text('Eski sprint görevi'), findsOneWidget);
  });

  testWidgets('extra ile açılan panoda başka sprint seçilebilir', (
    tester,
  ) async {
    await _pumpBoard(tester, projectId: '1', sprintId: 2);
    expect(_selectedSprint('Sprint 2'), findsOneWidget);

    await _selectSprint(tester, 'Sprint 3');

    expect(_selectedSprint('Sprint 3'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);
  });

  testWidgets('sprint yüklenemezse hata çıkar ve tekrar denenebilir', (
    tester,
  ) async {
    final servis = _FakeTaskService(_gorevler);
    await _pumpBoard(tester, projectId: '1', taskService: servis);

    servis.error = const ApiException('Sunucuya ulaşılamadı');
    await _selectSprint(tester, 'Sprint 2');
    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
    expect(find.text('Yapılacak (0 · 0 SP)'), findsOneWidget);

    servis.error = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(_selectedSprint('Sprint 2'), findsOneWidget);
    expect(find.text('Bitti (1 · 3 SP)'), findsOneWidget);
  });

  testWidgets('360 px genişlikte uzun başlık ve adla taşma olmaz', (
    tester,
  ) async {
    final uzun = _gorev(
      1,
      'Çok uzun bir görev başlığı ' * 6,
      TaskStatus.todo,
      puan: 13,
    ).copyWith(assignedUserName: 'Uzun Adlı Bir Ekip Üyesi ' * 3);
    await _pumpBoard(
      tester,
      projectId: '1',
      taskService: _FakeTaskService([uzun]),
    );

    expect(find.byType(TaskCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
