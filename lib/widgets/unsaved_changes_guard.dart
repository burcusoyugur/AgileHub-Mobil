import 'package:flutter/material.dart';

/// "Kaydedilmemiş değişiklikler var" diyaloğunu gösterir.
///
/// Kullanıcı "Çık" derse `true`, "Vazgeç" der ya da diyaloğu kapatırsa `false`
/// döner.
///
/// Uygulamadaki geri düğmeleri `context.go(...)` kullandığı için
/// [UnsavedChangesGuard]'a takılmaz; form ekranı kendi geri düğmesinde şöyle
/// kullanmalı:
///
/// ```dart
/// onPressed: () async {
///   if (!_hasChanges || await confirmDiscardChanges(context)) {
///     if (context.mounted) context.go('/projects/$projectId');
///   }
/// }
/// ```
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: const Text(
        'Kaydedilmemiş değişiklikler var. Çıkmak istiyor musun?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Çık'),
        ),
      ],
    ),
  );
  return discard ?? false;
}

/// [hasChanges] true iken sistem geri tuşunu yakalar ve önce
/// [confirmDiscardChanges] diyaloğunu gösterir.
class UnsavedChangesGuard extends StatelessWidget {
  final bool hasChanges;
  final Widget child;

  const UnsavedChangesGuard({
    super.key,
    required this.hasChanges,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !hasChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscardChanges(context)) {
          navigator.pop(result);
        }
      },
      child: child,
    );
  }
}
