import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/screens/project_detail_screen.dart';
import 'package:agilehub_mobil/screens/projects_screen.dart';
import 'package:agilehub_mobil/screens/task_form_screen.dart';
import 'package:agilehub_mobil/services/api_client.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/api_project_service.dart';
import 'package:agilehub_mobil/services/api_sprint_service.dart';
import 'package:agilehub_mobil/services/api_task_service.dart';
import 'package:agilehub_mobil/services/project_service.dart';
import 'package:agilehub_mobil/services/sprint_service.dart';
import 'package:agilehub_mobil/services/task_service.dart';

/// Gerçek API servisleri; sunucu [handler] ile taklit edilir.
List<Provider<Object>> _services(MockClientHandler handler) {
  final client = ApiClient(
    tokenProvider: () => 'token',
    httpClient: MockClient(handler),
    baseUrl: 'http://test.local',
  );
  return [
    Provider<ProjectService>.value(value: ApiProjectService(client)),
    Provider<SprintService>.value(value: ApiSprintService(client)),
    Provider<TaskService>.value(value: ApiTaskService(client)),
  ];
}

Future<void> _pump(
  WidgetTester tester, {
  required String location,
  required MockClientHandler handler,
}) async {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/projects',
        builder: (context, state) => const ProjectsScreen(),
      ),
      GoRoute(
        path: '/projects/:projectId',
        builder: (context, state) =>
            ProjectDetailScreen(projectId: state.pathParameters['projectId']!),
      ),
      GoRoute(
        path: '/projects/:projectId/task/new',
        builder: (context, state) =>
            TaskFormScreen(projectId: state.pathParameters['projectId']!),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ..._services(handler),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

http.Response _jsonResponse(Object body, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('sunucu kapalıyken Projelerim bağlantı mesajı ve Tekrar dene '
      'gösterir', (tester) async {
    await _pump(
      tester,
      location: '/projects',
      handler: (_) async => throw const SocketException('bağlantı reddedildi'),
    );

    expect(find.text(ErrorMessages.connection), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('üyesi olunmayan proje (403) kilit simgesiyle açıklanır', (
    tester,
  ) async {
    await _pump(
      tester,
      location: '/projects/3',
      handler: (_) async => http.Response('', 403),
    );

    expect(find.text(ErrorMessages.forbidden), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });

  testWidgets('silinmiş proje (404) "Proje bulunamadı" der', (tester) async {
    await _pump(
      tester,
      location: '/projects/99',
      handler: (_) async => http.Response('', 404),
    );

    expect(find.text('Proje bulunamadı'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('formda sunucu İngilizce hata dönerse Türkçe bildirim çıkar, '
      'form ekranda kalır', (tester) async {
    await _pump(
      tester,
      location: '/projects/1/task/new',
      handler: (request) async {
        if (request.url.path == '/api/projeler/1/uyeler') {
          return _jsonResponse([], 200);
        }
        return _jsonResponse({
          'title': 'One or more validation errors occurred.',
          'errors': {
            r'$.storyPoint': [
              'The JSON value could not be converted to System.Int32.',
            ],
          },
        }, 400);
      },
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık *'),
      'Yeni görev',
    );
    await tester.scrollUntilVisible(
      find.text('Kaydet'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text(ErrorMessages.unreadable), findsOneWidget);
    expect(find.textContaining('JSON'), findsNothing);
    expect(find.text('Görev Ekle'), findsOneWidget);
  });
}
