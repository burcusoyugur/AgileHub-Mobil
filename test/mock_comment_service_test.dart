import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/data/sample_data.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/mock_comment_service.dart';

const _service = MockCommentService(delay: Duration.zero);

Matcher _apiException(String message, int statusCode) => isA<ApiException>()
    .having((e) => e.message, 'message', message)
    .having((e) => e.statusCode, 'statusCode', statusCode);

void main() {
  setUp(MockCommentService.reset);

  test('hazır yorumları eskiden yeniye döndürür', () async {
    final comments = await _service.getComments(7);

    expect(comments, hasLength(2));
    expect(comments.first.userName, 'Erkim Berk Ünsal');
    expect(comments.last.userId, SampleData.demoUserId);
    expect(comments.first.createdAt.isBefore(comments.last.createdAt), isTrue);
  });

  test('yorumu olmayan görevde boş liste döner', () async {
    expect(await _service.getComments(1), isEmpty);
  });

  test('olmayan görevde 404 fırlatır', () async {
    await expectLater(
      _service.getComments(9999),
      throwsA(_apiException('Görev bulunamadı', 404)),
    );
    await expectLater(
      _service.addComment(9999, 'Merhaba'),
      throwsA(_apiException('Görev bulunamadı', 404)),
    );
  });

  test(
    'eklenen yorum demo kullanıcısı adına yazılır ve listede görünür',
    () async {
      final added = await _service.addComment(1, '  İlk yorum\nikinci satır  ');

      expect(added.taskId, 1);
      expect(added.userId, SampleData.demoUserId);
      expect(added.userName, 'Demo Kullanıcı');
      expect(added.content, 'İlk yorum\nikinci satır');

      final comments = await _service.getComments(1);
      expect(comments.map((c) => c.id), [added.id]);
    },
  );

  test('boş ya da 2000 karakterden uzun yorumda 400 fırlatır', () async {
    await expectLater(
      _service.addComment(1, '   '),
      throwsA(_apiException('Yorum boş olamaz.', 400)),
    );
    await expectLater(
      _service.addComment(1, 'a' * 2001),
      throwsA(_apiException('Yorum en fazla 2000 karakter olabilir.', 400)),
    );
    expect(await _service.addComment(1, 'a' * 2000), isNotNull);
  });

  test('kendi yorumunu siler', () async {
    await _service.deleteComment(2);

    final comments = await _service.getComments(7);
    expect(comments.map((c) => c.id), [1]);
  });

  test('başkasının yorumunu silmeye çalışınca 403 fırlatır', () async {
    await expectLater(
      _service.deleteComment(1),
      throwsA(_apiException('Bu yorumu yalnızca yazan silebilir', 403)),
    );
    expect(await _service.getComments(7), hasLength(2));
  });

  test('olmayan yorumu silmeye çalışınca 404 fırlatır', () async {
    await expectLater(
      _service.deleteComment(9999),
      throwsA(_apiException('Yorum bulunamadı', 404)),
    );
  });

  test('reset eklenen ve silinen yorumları geri alır', () async {
    await _service.addComment(1, 'Geçici');
    await _service.deleteComment(2);

    MockCommentService.reset();

    expect(await _service.getComments(1), isEmpty);
    expect(await _service.getComments(7), hasLength(2));
  });
}
