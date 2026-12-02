import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/widgets/unsaved_changes_guard.dart';

/// Ana sayfadan "Form" sayfasını açar; form sayfası [UnsavedChangesGuard] ile
/// sarılıdır.
Widget _app({required bool hasChanges}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => UnsavedChangesGuard(
                  hasChanges: hasChanges,
                  child: const Scaffold(body: Text('Form')),
                ),
              ),
            ),
            child: const Text('Aç'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openForm(WidgetTester tester) async {
  await tester.tap(find.text('Aç'));
  await tester.pumpAndSettle();
  expect(find.text('Form'), findsOneWidget);
}

void main() {
  const dialogText = 'Kaydedilmemiş değişiklikler var. Çıkmak istiyor musun?';

  testWidgets('değişiklik yokken geri tuşu diyalog göstermeden çıkar', (
    tester,
  ) async {
    await tester.pumpWidget(_app(hasChanges: false));
    await _openForm(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text(dialogText), findsNothing);
    expect(find.text('Form'), findsNothing);
  });

  testWidgets('değişiklik varken "Vazgeç" formda bırakır', (tester) async {
    await tester.pumpWidget(_app(hasChanges: true));
    await _openForm(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(dialogText), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(find.text(dialogText), findsNothing);
    expect(find.text('Form'), findsOneWidget);
  });

  testWidgets('değişiklik varken "Çık" formdan çıkarır', (tester) async {
    await tester.pumpWidget(_app(hasChanges: true));
    await _openForm(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();

    expect(find.text('Form'), findsNothing);
  });

  testWidgets('confirmDiscardChanges: Çık true, Vazgeç false döner', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await confirmDiscardChanges(context),
            child: const Text('Sor'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Sor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('Sor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });
}
