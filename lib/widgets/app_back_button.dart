import 'package:flutter/material.dart';

/// Üst bardaki geri düğmesi; Android geri tuşu ve geri hareketi de aynı yere
/// gider.
///
/// Rotalar düz tanımlı ve ekranlar arası geçiş `context.go(...)` ile yapıldığı
/// için gezinme yığınında hep tek sayfa vardır. Bu yüzden sistem geri tuşu bir
/// önceki ekrana dönmek yerine uygulamayı kapatıyordu. Düğme sayfaya bir
/// [PopScope] ekler ve sistemden gelen geri isteğini de [onPressed]'e verir.
/// Açık bir diyalog ya da alt sayfa varsa geri tuşu önce onu kapatır.
class AppBackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const AppBackButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) onPressed();
      },
      child: BackButton(onPressed: onPressed),
    );
  }
}
