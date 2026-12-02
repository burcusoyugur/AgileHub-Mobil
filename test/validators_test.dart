import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/utils/validators.dart';

void main() {
  group('Validators.taskTitle', () {
    test('boş ve sadece boşluk geçersiz', () {
      expect(Validators.taskTitle(null), 'Başlık boş olamaz');
      expect(Validators.taskTitle(''), 'Başlık boş olamaz');
      expect(Validators.taskTitle('   '), 'Başlık boş olamaz');
    });

    test('300 karakter geçerli, 301 geçersiz', () {
      expect(Validators.taskTitle('a' * 300), isNull);
      expect(
        Validators.taskTitle('a' * 301),
        'Başlık en fazla 300 karakter olabilir',
      );
    });

    test('baştaki ve sondaki boşluklar sayılmaz', () {
      expect(Validators.taskTitle('  ${'a' * 300}  '), isNull);
    });
  });

  group('Validators.storyPoints', () {
    test('boş geçerli (isteğe bağlı)', () {
      expect(Validators.storyPoints(null), isNull);
      expect(Validators.storyPoints(''), isNull);
      expect(Validators.storyPoints('  '), isNull);
    });

    test('0 ve 100 geçerli', () {
      expect(Validators.storyPoints('0'), isNull);
      expect(Validators.storyPoints('5'), isNull);
      expect(Validators.storyPoints('100'), isNull);
    });

    test('-1 ve 101 aralık dışı', () {
      const message = 'Story point 0 ile 100 arasında olmalı';
      expect(Validators.storyPoints('-1'), message);
      expect(Validators.storyPoints('101'), message);
    });

    test('sayı olmayan ya da tam sayı olmayan geçersiz', () {
      const message = 'Story point sayı olmalı';
      expect(Validators.storyPoints('abc'), message);
      expect(Validators.storyPoints('2.5'), message);
    });
  });

  group('Validators.comment', () {
    test('boş ve sadece boşluk geçersiz', () {
      expect(Validators.comment(null), 'Yorum boş olamaz');
      expect(Validators.comment(''), 'Yorum boş olamaz');
      expect(Validators.comment(' \n '), 'Yorum boş olamaz');
    });

    test('2000 karakter geçerli, 2001 geçersiz', () {
      expect(Validators.comment('a' * 2000), isNull);
      expect(
        Validators.comment('a' * 2001),
        'Yorum en fazla 2000 karakter olabilir',
      );
    });
  });
}
