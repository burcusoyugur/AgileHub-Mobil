import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/data/sample_data.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/models/user.dart';
import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/screens/task_detail_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/comment_service.dart';
import 'package:agilehub_mobil/services/mock_comment_service.dart';
import 'package:agilehub_mobil/services/mock_sprint_service.dart';
import 'package:agilehub_mobil/services/mock_task_service.dart';
import 'package:agilehub_mobil/services/sprint_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';
import 'package:agilehub_mobil/utils/formatters.dart';

/// Örnek veride Sprint 3'teki görev: Yapılıyor, Yüksek, 5 SP, Demo Kullanıcı.
const _sprintGorevi = 10;

/// Örnek veride backlog görevi: sprintsiz ve atanmamış.
const _backlogGorevi = 15;

/// Sahte yorum servisinde iki yorumu olan görev (Sprint 3).
const _yorumluGorev = 7;

/// Giriş yapmış kullanıcı: sahte servislerdeki "Demo Kullanıcı".
class _FakeAuth extends AuthProvider {
  @override
  User? get currentUser => const User(
    id: SampleData.demoUserId,
    email: 'admin@agilehub.local',
    firstName: 'Demo',
    lastName: 'Kullanıcı',
  );
}

/// Açıklamalı tek bir görevi döndüren sahte servis (örnek veride açıklama yok).
class _TekGorevServisi implements TaskService {
  final Task task;

  _TekGorevServisi(this.task);

  @override
  Future<Task> getTask(int id) async {
    if (id != task.id) {
      throw const ApiException('Görev bulunamadı', statusCode: 404);
    }
    return task;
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
  Future<Task> updateStatus(int taskId, TaskStatus status) =>
      throw UnimplementedError();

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
  Future<void> deleteTask(int taskId) async {
    throw const ApiException('Sunucuya ulaşılamadı');
  }

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) => throw UnimplementedError();
}

/// Detay ekranını açar; pano ve düzenleme rotaları yalnızca nereye
/// gidildiğini gösteren yer tutuculardır.
Future<void> _pumpDetail(
  WidgetTester tester,
  String taskId, {
  TaskService taskService = const MockTaskService(delay: Duration.zero),
}) async {
  final router = GoRouter(
    initialLocation: '/projects/1/task/$taskId',
    routes: [
      GoRoute(
        path: '/projects/:projectId/board',
        // Scaffold: silme bildirimi (SnackBar) panoda görünebilsin diye.
        builder: (context, state) =>
            Scaffold(body: Text('Pano: ${state.extra}')),
      ),
      GoRoute(
        path: '/projects/:projectId/task/:taskId',
        builder: (context, state) => TaskDetailScreen(
          projectId: state.pathParameters['projectId']!,
          taskId: state.pathParameters['taskId']!,
        ),
      ),
      GoRoute(
        path: '/projects/:projectId/task/:taskId/edit',
        builder: (context, state) =>
            Text('Düzenle: ${state.pathParameters['taskId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TaskService>.value(value: taskService),
        Provider<SprintService>.value(
          value: const MockSprintService(delay: Duration.zero),
        ),
        Provider<CommentService>.value(
          value: const MockCommentService(delay: Duration.zero),
        ),
        ChangeNotifierProvider<AuthProvider>(create: (_) => _FakeAuth()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

String _durumEtiketi(WidgetTester tester) {
  final pill = find.byKey(const ValueKey('task-detail-status'));
  return tester
      .widget<Text>(find.descendant(of: pill, matching: find.byType(Text)))
      .data!;
}

void main() {
  tearDown(() {
    MockTaskService.resetStatusOverrides();
    MockCommentService.reset();
  });

  testWidgets('görevin yorumlarını gösterir', (tester) async {
    await _pumpDetail(tester, '$_yorumluGorev');

    // Ekranda yorum kutusunun da kaydırılabilir alanı var; sayfanın kendisi kaydırılır.
    final sayfa = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Yorumlar (2)'),
      200,
      scrollable: sayfa,
    );
    expect(find.text('Yorumlar (2)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Teşekkürler, yarın gerçek veriyle deniyorum.'),
      200,
      scrollable: sayfa,
    );
    expect(
      find.text('Teşekkürler, yarın gerçek veriyle deniyorum.'),
      findsOneWidget,
    );
  });

  testWidgets('silme onaylanınca görevi siler ve panoya döner', (tester) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.tap(find.byTooltip('Görevi sil'));
    await tester.pumpAndSettle();
    expect(find.text('Görevi sil'), findsOneWidget); // diyalog başlığı
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Sil')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pano: 3'), findsOneWidget);
    expect(find.text('Görev silindi'), findsOneWidget);

    // Sahte servisin beklemesi gerçek zamanda çalışsın diye runAsync.
    Object? hata;
    await tester.runAsync(() async {
      try {
        await const MockTaskService(delay: Duration.zero)
            .getTask(_sprintGorevi);
      } catch (e) {
        hata = e;
      }
    });
    expect(hata, isA<ApiException>().having((e) => e.statusCode, 'kod', 404));
  });

  testWidgets('silmede "Vazgeç" görevi silmez', (tester) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.tap(find.byTooltip('Görevi sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(find.text('Görev Detayı'), findsOneWidget);
    final gorev = await tester.runAsync(
      () => const MockTaskService(delay: Duration.zero).getTask(_sprintGorevi),
    );
    expect(gorev?.id, _sprintGorevi);
  });

  testWidgets('silme başarısız olursa ekranda kalır ve hatayı gösterir', (
    tester,
  ) async {
    final gorev = Task(
      id: 79,
      projectId: 1,
      sprintId: 3,
      title: 'Silinemeyen görev',
      status: TaskStatus.todo,
      priority: TaskPriority.medium,
      createdAt: DateTime(2026, 11, 30),
    );
    await _pumpDetail(tester, '79', taskService: _TekGorevServisi(gorev));

    await tester.tap(find.byTooltip('Görevi sil'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Sil')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Görev Detayı'), findsOneWidget);
    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
  });

  testWidgets('görevin bilgilerini gösterir', (tester) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    expect(find.text('Görev Detayı'), findsOneWidget);
    expect(find.text('Proje detayında aktif sprint kartı'), findsOneWidget);
    expect(_durumEtiketi(tester), 'Yapılıyor');
    expect(find.text('Yüksek'), findsOneWidget);
    expect(find.text('Sprint 3'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Demo Kullanıcı'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Açıklama eklenmemiş.'), findsOneWidget);
    expect(find.text('Durumu değiştir'), findsOneWidget);
  });

  testWidgets('backlog görevinde "Backlog" ve "Atanmamış" yazar', (
    tester,
  ) async {
    await _pumpDetail(tester, '$_backlogGorevi');

    expect(find.text('Backlog'), findsOneWidget);
    expect(find.text('Atanmamış'), findsOneWidget);
  });

  testWidgets('açıklama varsa onu gösterir', (tester) async {
    final gorev = Task(
      id: 77,
      projectId: 1,
      title: 'Açıklamalı görev',
      description: 'Birinci satır\nİkinci satır',
      status: TaskStatus.todo,
      priority: TaskPriority.low,
      createdAt: DateTime(2026, 11, 30),
    );
    await _pumpDetail(tester, '77', taskService: _TekGorevServisi(gorev));

    expect(find.text('Birinci satır\nİkinci satır'), findsOneWidget);
    expect(find.text('Açıklama eklenmemiş.'), findsNothing);
    expect(find.text('–'), findsOneWidget); // story point yok
    expect(find.text(formatDate(DateTime(2026, 11, 30))), findsOneWidget);
  });

  testWidgets('olmayan görevde hata ve "Tekrar dene" gösterir', (tester) async {
    await _pumpDetail(tester, '999999');

    expect(find.text('Görev bulunamadı'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('sayı olmayan id\'de "Görev bulunamadı" gösterir', (
    tester,
  ) async {
    await _pumpDetail(tester, 'abc');

    expect(find.text('Görev bulunamadı'), findsOneWidget);
  });

  testWidgets('durumu değiştirince çip güncellenir ve bildirim çıkar', (
    tester,
  ) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.tap(find.text('Durumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Test'));
    await tester.pumpAndSettle();

    expect(_durumEtiketi(tester), 'Test');
    expect(find.text("Görev 'Test' sütununa taşındı"), findsOneWidget);
  });

  testWidgets('Düzenle düzenleme sayfasına gider', (tester) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();

    expect(find.text('Düzenle: $_sprintGorevi'), findsOneWidget);
  });

  testWidgets('geri dönünce pano görevin sprintini açar', (tester) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Pano: 3'), findsOneWidget);
  });

  testWidgets('Android geri tuşu da panoya döner, uygulamayı kapatmaz', (
    tester,
  ) async {
    await _pumpDetail(tester, '$_sprintGorevi');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Pano: 3'), findsOneWidget);
  });

  testWidgets('backlog görevinden geri dönünce sprint verilmez', (
    tester,
  ) async {
    await _pumpDetail(tester, '$_backlogGorevi');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Pano: null'), findsOneWidget);
  });

  testWidgets('360 px genişlikte uzun başlıkla taşmaz', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final gorev = Task(
      id: 78,
      projectId: 1,
      sprintId: 3,
      title: 'Çok uzun bir görev başlığı ' * 6,
      status: TaskStatus.testing,
      priority: TaskPriority.critical,
      storyPoints: 13,
      assignedUserName: 'Esra Meriç Topaktaş',
      createdAt: DateTime(2026, 11, 30),
    );
    await _pumpDetail(tester, '78', taskService: _TekGorevServisi(gorev));

    expect(tester.takeException(), isNull);
    expect(find.text('Esra Meriç Topaktaş'), findsOneWidget);
  });

  testWidgets('büyük yazıda bilgi etiketi değerin üstüne geçer, bölünmez', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pumpDetail(tester, '$_yorumluGorev');
    await tester.scrollUntilVisible(
      find.text('Oluşturulma'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    // 110 dp'lik sütunda "Oluşturul-ma" diye iki satıra bölünüyordu; artık
    // tek kelimelik "Sprint" etiketi gibi tek satır.
    expect(
      tester.getSize(find.text('Oluşturulma')).height,
      tester.getSize(find.text('Sprint')).height,
    );
    // Etiket değerin üstünde, aynı hizada.
    expect(
      tester.getTopLeft(find.text('Story point')).dy,
      lessThan(tester.getTopLeft(find.text('5')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Story point')).dx,
      tester.getTopLeft(find.text('5')).dx,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('normal yazıda bilgi etiketi değerle aynı satırda', (
    tester,
  ) async {
    await _pumpDetail(tester, '$_yorumluGorev');
    await tester.scrollUntilVisible(
      find.text('Story point'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(
      tester.getTopLeft(find.text('Story point')).dy,
      tester.getTopLeft(find.text('5')).dy,
    );
  });
}
