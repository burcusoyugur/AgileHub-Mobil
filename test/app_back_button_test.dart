import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:agilehub_mobil/widgets/app_back_button.dart';

/// Uygulamadaki gibi düz iki rota: '/ust' ve '/alt'. Geçiş `context.go` ile
/// olduğu için gezinme yığınında hep tek sayfa vardır.
Future<void> _pumpApp(WidgetTester tester) async {
  final router = GoRouter(
    initialLocation: '/alt',
    routes: [
      GoRoute(
        path: '/ust',
        builder: (context, state) => const Scaffold(body: Text('Üst ekran')),
      ),
      GoRoute(
        path: '/alt',
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('Alt ekran'),
            leading: AppBackButton(onPressed: () => context.go('/ust')),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('üst bardaki düğme üst ekrana döner', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Üst ekran'), findsOneWidget);
  });

  testWidgets('Android geri tuşu da aynı yere döner', (tester) async {
    await _pumpApp(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Üst ekran'), findsOneWidget);
  });

  testWidgets('açık diyalog varken geri tuşu önce diyaloğu kapatır', (
    tester,
  ) async {
    await _pumpApp(tester);
    showDialog<void>(
      context: tester.element(find.text('Alt ekran')),
      builder: (_) => const AlertDialog(content: Text('Diyalog')),
    );
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Diyalog'), findsNothing);
    expect(find.text('Alt ekran'), findsOneWidget);
  });
}
