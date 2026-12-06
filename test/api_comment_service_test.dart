import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:agilehub_mobil/services/api_client.dart';
import 'package:agilehub_mobil/services/api_comment_service.dart';
import 'package:agilehub_mobil/services/api_exception.dart';

const _baseUrl = 'http://test.local';

/// Her isteği [istekler]e kaydeden ve [cevap] ile yanıt veren sahte sunucu.
ApiCommentService _service(
  http.Response Function(http.Request request) cevap, {
  List<http.Request>? istekler,
}) {
  return ApiCommentService(
    ApiClient(
      tokenProvider: () => 'token',
      baseUrl: _baseUrl,
      httpClient: MockClient((request) async {
        istekler?.add(request);
        return cevap(request);
      }),
    ),
  );
}

http.Response _json(Object govde, [int kod = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(govde)),
  kod,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _problem(String detay, int kod) =>
    _json({'title': 'Bad Request', 'status': kod, 'detail': detay}, kod);

Map<String, Object?> _yorum(int id, {String metin = 'Merhaba'}) => {
  'id': id,
  'gorevId': 5,
  'yazanKullaniciId': 'kullanici-1',
  'yazanKullaniciAdi': 'Gözde Sarı',
  'metin': metin,
  'olusturmaTarihi': '2026-12-01T11:00:00',
};

Matcher _apiException(String message, int statusCode) => isA<ApiException>()
    .having((e) => e.message, 'message', message)
    .having((e) => e.statusCode, 'statusCode', statusCode);

void main() {
  group('getComments', () {
    test('görevin yorumlarını doğru yoldan alır ve çözer', () async {
      final istekler = <http.Request>[];
      final service = _service(
        (_) => _json([_yorum(1), _yorum(2, metin: 'Teşekkürler')]),
        istekler: istekler,
      );

      final comments = await service.getComments(5);

      expect(istekler.single.method, 'GET');
      expect(istekler.single.url.path, '/api/gorevler/5/yorumlar');
      expect(comments.map((c) => c.id), [1, 2]);
      expect(comments.last.content, 'Teşekkürler');
      expect(comments.first.userName, 'Gözde Sarı');
    });

    test('404 → "Görev bulunamadı"', () async {
      final service = _service((_) => http.Response('', 404));

      await expectLater(
        service.getComments(5),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });

    test('403 olduğu gibi iletilir', () async {
      final service = _service((_) => http.Response('', 403));

      await expectLater(
        service.getComments(5),
        throwsA(_apiException('Bu kayda erişim yetkin yok', 403)),
      );
    });
  });

  group('addComment', () {
    test('metni POST gövdesinde gönderir, 201 cevabını çözer', () async {
      final istekler = <http.Request>[];
      final service = _service(
        (_) => _json(_yorum(10, metin: 'Yeni yorum'), 201),
        istekler: istekler,
      );

      final comment = await service.addComment(5, 'Yeni yorum');

      final istek = istekler.single;
      expect(istek.method, 'POST');
      expect(istek.url.path, '/api/gorevler/5/yorumlar');
      expect(jsonDecode(istek.body), {'metin': 'Yeni yorum'});
      expect(comment.id, 10);
      expect(comment.content, 'Yeni yorum');
    });

    test('400 → sunucunun Türkçe mesajı', () async {
      final service = _service((_) => _problem('Yorum boş olamaz.', 400));

      await expectLater(
        service.addComment(5, ''),
        throwsA(_apiException('Yorum boş olamaz.', 400)),
      );
    });

    test('404 → "Görev bulunamadı"', () async {
      final service = _service((_) => http.Response('', 404));

      await expectLater(
        service.addComment(5, 'Merhaba'),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('deleteComment', () {
    test('DELETE isteği atar, 204 cevabında hata yok', () async {
      final istekler = <http.Request>[];
      final service = _service(
        (_) => http.Response('', 204),
        istekler: istekler,
      );

      await service.deleteComment(12);

      expect(istekler.single.method, 'DELETE');
      expect(istekler.single.url.path, '/api/yorumlar/12');
    });

    test('403 → "Bu yorumu yalnızca yazan silebilir"', () async {
      final service = _service((_) => http.Response('', 403));

      await expectLater(
        service.deleteComment(12),
        throwsA(_apiException('Bu yorumu yalnızca yazan silebilir', 403)),
      );
    });

    test('404 → "Yorum bulunamadı"', () async {
      final service = _service((_) => http.Response('', 404));

      await expectLater(
        service.deleteComment(12),
        throwsA(_apiException('Yorum bulunamadı', 404)),
      );
    });
  });
}
