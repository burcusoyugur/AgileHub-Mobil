import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:agilehub_mobil/services/api_client.dart';
import 'package:agilehub_mobil/services/api_exception.dart';

List<int> _json(Object body) => utf8.encode(jsonEncode(body));

/// Her isteği [handler] ile cevaplayan istemci.
ApiClient _client(MockClientHandler handler) => ApiClient(
  tokenProvider: () => 'token',
  httpClient: MockClient(handler),
  baseUrl: 'http://test.local',
);

Matcher _apiException(String message, int? statusCode) => isA<ApiException>()
    .having((e) => e.message, 'message', message)
    .having((e) => e.statusCode, 'statusCode', statusCode);

void main() {
  group('problemMessage', () {
    test('Türkçe detail olduğu gibi gösterilir', () {
      expect(
        problemMessage(_json({'detail': 'Başlık zorunludur.'})),
        'Başlık zorunludur.',
      );
    });

    test('bozuk JSON gövdesindeki İngilizce hata gösterilmez', () {
      // ASP.NET'in bozuk istekte döndürdüğü gövde.
      final body = _json({
        'title': 'One or more validation errors occurred.',
        'errors': {
          r'$.storyPoint': [
            'The JSON value could not be converted to System.Nullable`1'
                '[System.Int32]. Path: \$.storyPoint | LineNumber: 0 | '
                'BytePositionInLine: 20.',
          ],
          'istek': ['The istek field is required.'],
        },
      });

      expect(problemMessage(body), ErrorMessages.unreadable);
    });

    test('yalnızca \$ anahtarı varsa genel mesaj döner', () {
      expect(
        problemMessage(
          _json({
            'errors': {
              r'$': ["'}' is invalid after a value. Expected either ','."],
            },
          }),
        ),
        ErrorMessages.unreadable,
      );
    });

    test('İngilizce alan hatası yerine Türkçe mesaj seçilir', () {
      expect(
        problemMessage(
          _json({
            'errors': {
              'Oncelik': ['The Oncelik field is required.'],
              'Baslik': ['Başlık zorunludur.'],
            },
          }),
        ),
        'Başlık zorunludur.',
      );
    });

    test('iç tip adı geçen detail gösterilmez', () {
      expect(
        problemMessage(
          _json({'detail': 'AgileHub.Models.GorevGuncelleIstegi okunamadı'}),
        ),
        ErrorMessages.unreadable,
      );
    });

    test('teknik detail varsa errors içindeki Türkçe mesaja geçilir', () {
      expect(
        problemMessage(
          _json({
            'detail': 'The JSON value could not be converted.',
            'errors': {
              'Baslik': ['Başlık en fazla 300 karakter olabilir.'],
            },
          }),
        ),
        'Başlık en fazla 300 karakter olabilir.',
      );
    });

    test('boş, HTML ya da JSON olmayan gövdede null döner', () {
      expect(problemMessage([]), isNull);
      expect(
        problemMessage(utf8.encode('<html><body>Hata</body></html>')),
        isNull,
      );
      expect(problemMessage(utf8.encode('Bad Request')), isNull);
      expect(problemMessage(_json(['liste'])), isNull);
    });

    test('yalnızca İngilizce title varsa null döner', () {
      expect(
        problemMessage(_json({'title': 'Bad Request', 'status': 400})),
        isNull,
      );
    });
  });

  group('ApiClient hata mesajları', () {
    test('sunucu kapalıyken bağlantı mesajı', () async {
      await expectLater(
        _client((_) async => throw const SocketException('refused')).get('/x'),
        throwsA(_apiException(ErrorMessages.connection, null)),
      );
    });

    test('zaman aşımında ayrı mesaj, yine bağlantı hatası sayılır', () async {
      final future = _client((_) async => throw TimeoutException('yavaş'))
          .get('/x');

      await expectLater(
        future,
        throwsA(_apiException(ErrorMessages.timeout, null)),
      );
      await future.catchError((Object e) {
        expect((e as ApiException).isConnectionError, isTrue);
        return null;
      });
    });

    test('400 bozuk istekte İngilizce metin yerine Türkçe mesaj', () async {
      await expectLater(
        _client(
          (_) async => http.Response.bytes(
            _json({
              'errors': {
                r'$': ['The JSON value could not be converted.'],
              },
            }),
            400,
          ),
        ).post('/x', {}),
        throwsA(_apiException(ErrorMessages.unreadable, 400)),
      );
    });

    test('400 HTML gövdede genel geçersiz bilgi mesajı', () async {
      await expectLater(
        _client((_) async => http.Response('<html>Bad</html>', 400)).get('/x'),
        throwsA(_apiException(ErrorMessages.invalid, 400)),
      );
    });

    test(
      '500 HTML sayfasında uygulama çökmez, sunucu mesajı görünür',
      () async {
        await expectLater(
          _client((_) async => http.Response('<html>Internal</html>', 500))
              .get('/x'),
          throwsA(_apiException(ErrorMessages.server, 500)),
        );
      },
    );

    test('başarılı cevap JSON değilse beklenmeyen hata', () async {
      await expectLater(
        _client((_) async => http.Response('<html>ok</html>', 200)).get('/x'),
        throwsA(_apiException(ErrorMessages.unexpected, 200)),
      );
    });

    test('401 oturumu düşürür ve ortak mesajı verir', () async {
      var calls = 0;
      final client = ApiClient(
        tokenProvider: () => 'bozuk-token',
        httpClient: MockClient((_) async => http.Response('', 401)),
        onUnauthorized: () => calls++,
        baseUrl: 'http://test.local',
      );

      await expectLater(
        client.get('/x'),
        throwsA(_apiException(ErrorMessages.sessionExpired, 401)),
      );
      expect(calls, 1);
    });
  });

  test('ortak mesajlarda İngilizce kelime yok', () {
    const messages = [
      ErrorMessages.connection,
      ErrorMessages.timeout,
      ErrorMessages.sessionExpired,
      ErrorMessages.forbidden,
      ErrorMessages.notFound,
      ErrorMessages.invalid,
      ErrorMessages.unreadable,
      ErrorMessages.conflict,
      ErrorMessages.server,
      ErrorMessages.unexpected,
    ];
    final english = RegExp(
      r'\b(the|error|server|not found|invalid|failed|request)\b',
      caseSensitive: false,
    );
    for (final message in messages) {
      expect(english.hasMatch(message), isFalse, reason: message);
    }
  });
}
