import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/data/sample_data.dart';
import 'package:agilehub_mobil/models/burndown.dart';
import 'package:agilehub_mobil/models/sprint.dart';
import 'package:agilehub_mobil/models/sprint_summary.dart';
import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/screens/sprint_summary_screen.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/mock_sprint_service.dart';
import 'package:agilehub_mobil/services/sprint_service.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';
import 'package:agilehub_mobil/widgets/burndown_chart.dart';
import 'package:agilehub_mobil/widgets/sprint_picker.dart';

/// Gerçek servisi sarar; istenen sprintler için grafik hatası verir ve
/// çağrıları kaydeder.
class _SpySprintService extends MockSprintService {
  final bool failBurndown;
  final List<int> summaryCalls = [];
  int burndownCalls = 0;

  _SpySprintService({this.failBurndown = false}) : super(delay: Duration.zero);

  @override
  Future<SprintSummary> getSummary(int sprintId) {
    summaryCalls.add(sprintId);
    return super.getSummary(sprintId);
  }

  @override
  Future<Burndown> getBurndown(int sprintId) {
    burndownCalls++;
    if (failBurndown && burndownCalls == 1) {
      return Future.error(const ApiException('Grafik yüklenemedi'));
    }
    return super.getBurndown(sprintId);
  }
}

Future<void> _pump(
  WidgetTester tester, {
  String location = '/projects/1/sprint-summary',
  SprintService? service,
  Size size = const Size(360, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/projects/:projectId',
        builder: (context, state) => const Text('Proje detay ekranı'),
        routes: [
          GoRoute(
            path: 'sprint-summary',
            builder: (context, state) => SprintSummaryScreen(
              projectId: state.pathParameters['projectId']!,
              sprintId: int.tryParse(
                state.uri.queryParameters['sprintId'] ?? '',
              ),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    Provider<SprintService>.value(
      value: service ?? const MockSprintService(delay: Duration.zero),
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

String _pickerName(WidgetTester tester) {
  final picker = tester.widget<SprintPicker>(find.byType(SprintPicker));
  return picker.sprints.firstWhere((s) => s.id == picker.selectedId).name;
}

void main() {
  final tasks3 = SampleData.tasks.where((t) => t.sprintId == 3).toList();
  final doneSp = tasks3
      .where((t) => t.status == TaskStatus.done)
      .fold<int>(0, (s, t) => s + (t.storyPoints ?? 0));
  final totalSp = tasks3.fold<int>(0, (s, t) => s + (t.storyPoints ?? 0));

  testWidgets('kartlar özetteki sayıları gösterir', (tester) async {
    await _pump(tester, location: '/projects/1/sprint-summary?sprintId=3');

    expect(find.text('%${doneSp * 100 ~/ totalSp}'), findsOneWidget);
    expect(find.text('$doneSp / $totalSp SP'), findsOneWidget);
    final done = tasks3.where((t) => t.status == TaskStatus.done).length;
    expect(find.text('$done / ${tasks3.length}'), findsOneWidget);
    expect(find.text('Kalan gün'), findsOneWidget);
    expect(find.text('Duruma göre'), findsOneWidget);
    for (final status in TaskStatus.values) {
      expect(find.text(status.label), findsWidgets);
    }
    expect(find.text('Ekip'), findsOneWidget);
    expect(find.byType(BurndownChart), findsOneWidget);
  });

  testWidgets('sprintId yokken aktif sprint seçilir', (tester) async {
    final service = _SpySprintService();
    await _pump(tester, service: service);

    expect(_pickerName(tester), 'Sprint 3');
    expect(service.summaryCalls, [3]);
  });

  testWidgets('tamamlanmış sprintin sprintId\'si ile o sprint açılır', (
    tester,
  ) async {
    final service = _SpySprintService();
    await _pump(
      tester,
      location: '/projects/1/sprint-summary?sprintId=1',
      service: service,
    );

    expect(_pickerName(tester), 'Sprint 1');
    expect(service.summaryCalls, [1]);
    expect(find.text('0 gün'), findsOneWidget);
    expect(find.text('%100'), findsOneWidget);
  });

  testWidgets('picker ile sprint değişince özet ve grafik yeniden yüklenir', (
    tester,
  ) async {
    final service = _SpySprintService();
    await _pump(tester, service: service);

    await tester.tap(find.byType(SprintPicker));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sprint 2').last);
    await tester.pumpAndSettle();

    expect(_pickerName(tester), 'Sprint 2');
    expect(service.summaryCalls, [3, 2]);
    expect(service.burndownCalls, 2);
  });

  testWidgets('iptal edilen sprintler seçicide görünmez', (tester) async {
    await _pump(tester);

    final picker = tester.widget<SprintPicker>(find.byType(SprintPicker));
    expect(
      picker.sprints.where((s) => s.status == SprintStatus.cancelled),
      isEmpty,
    );
  });

  testWidgets(
    'grafik hatasında ekranın geri kalanı görünür, tekrar dene çalışır',
    (tester) async {
      final service = _SpySprintService(failBurndown: true);
      await _pump(tester, service: service);

      expect(find.text('Grafik yüklenemedi'), findsOneWidget);
      expect(find.text('Duruma göre'), findsOneWidget);
      expect(find.text('Ekip'), findsOneWidget);
      expect(find.byType(BurndownChart), findsNothing);

      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.text('Grafik yüklenemedi'), findsNothing);
      expect(find.byType(BurndownChart), findsOneWidget);
    },
  );

  testWidgets('projede gösterilecek sprint yoksa boş durum çıkar', (
    tester,
  ) async {
    // Sprinti olmayan, ama var olan bir proje: sprintler boş dönen servis.
    await _pump(tester, service: _EmptySprintService());

    expect(find.text('Özeti gösterilecek sprint yok.'), findsOneWidget);
  });

  testWidgets('özet yüklenemezse hata ve tekrar dene gösterilir', (
    tester,
  ) async {
    await _pump(tester, service: _FailingSummaryService());

    expect(find.text('Sunucu hatası'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('360 px genişlikte taşma olmaz', (tester) async {
    await _pump(tester, location: '/projects/1/sprint-summary?sprintId=3');
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('en büyük yazıda (2.0) taşmaz, durum satırındaki SP kesilmez', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, location: '/projects/1/sprint-summary?sprintId=3');
    expect(tester.takeException(), isNull);

    // "1 görev · 3 SP" sığmazsa "…" ile kesilmez, alt satıra iner.
    final satirlar = find.textContaining(RegExp(r'görev · \d+\sSP$'));
    expect(satirlar, findsNWidgets(TaskStatus.values.length));
    for (final satir in satirlar.evaluate()) {
      final paragraph = satir.renderObject! as RenderParagraph;
      expect(paragraph.didExceedMaxLines, isFalse);
    }
  });

  group('summarySprintId', () {
    Sprint sprint(int id, SprintStatus status, int endDay) => Sprint(
      id: id,
      projectId: 1,
      name: 'S$id',
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 1, endDay),
      status: status,
      totalStoryPoints: 0,
      completedStoryPoints: 0,
    );

    test('istenen sprint listede varsa o, yoksa aktif', () {
      final list = [
        sprint(1, SprintStatus.completed, 10),
        sprint(2, SprintStatus.active, 20),
      ];
      expect(summarySprintId(list, requestedId: 1), 1);
      expect(summarySprintId(list, requestedId: 99), 2);
      expect(summarySprintId(list), 2);
    });

    test('aktif yoksa en son biten tamamlanmış sprint', () {
      final list = [
        sprint(1, SprintStatus.completed, 10),
        sprint(2, SprintStatus.completed, 20),
        sprint(3, SprintStatus.planned, 28),
      ];
      expect(summarySprintId(list), 2);
    });

    test('hiçbiri yoksa null', () {
      expect(summarySprintId([sprint(1, SprintStatus.planned, 5)]), isNull);
      expect(summarySprintId(const []), isNull);
    });
  });
}

class _EmptySprintService extends MockSprintService {
  _EmptySprintService() : super(delay: Duration.zero);

  @override
  Future<List<Sprint>> getSprints(int projectId) async => const [];
}

class _FailingSummaryService extends MockSprintService {
  _FailingSummaryService() : super(delay: Duration.zero);

  @override
  Future<SprintSummary> getSummary(int sprintId) =>
      Future.error(const ApiException('Sunucu hatası', statusCode: 500));
}
