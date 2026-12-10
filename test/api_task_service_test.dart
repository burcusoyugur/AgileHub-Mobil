import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:agilehub_mobil/models/task.dart';
import 'package:agilehub_mobil/models/task_filter.dart';
import 'package:agilehub_mobil/services/api_client.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/api_task_service.dart';

const _baseUrl = 'http://test.local';

/// Gelen istekleri [istekler]e kaydeden sahte sunucu. Yol → cevap eşlemesi
/// kullanır; listede olmayan yol 404, [hatalar]daki yol verilen kodu döner.
ApiClient _client(
  Map<String, Object> cevaplar, {
  List<Uri>? istekler,
  Map<String, int> hatalar = const {},
}) {
  return ApiClient(
    tokenProvider: () => 'token',
    baseUrl: _baseUrl,
    httpClient: MockClient((request) async {
      istekler?.add(request.url);
      final hata = hatalar[request.url.path];
      if (hata != null) return http.Response('', hata);
      final govde = cevaplar[request.url.path];
      if (govde == null) return http.Response('', 404);
      return http.Response.bytes(
        utf8.encode(jsonEncode(govde)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Map<String, Object?> _gorev(
  int id, {
  String durum = 'Yapilacak',
  String oncelik = 'Orta',
  int? sprintId = 3,
  String? atanan = 'Gözde Sarı',
  int? storyPoint = 5,
}) => {
  'id': id,
  'projeId': 1,
  'sprintId': sprintId,
  'baslik': 'Görev $id',
  'aciklama': null,
  'durum': durum,
  'oncelik': oncelik,
  'storyPoint': storyPoint,
  'atananKullaniciId': atanan == null ? null : 'kullanici-1',
  'atananKullaniciAdi': atanan,
  'olusturmaTarihi': '2026-11-05T10:00:00',
};

Matcher _apiException(String message, int statusCode) => isA<ApiException>()
    .having((e) => e.message, 'message', message)
    .having((e) => e.statusCode, 'statusCode', statusCode);

void main() {
  group('ApiTaskService', () {
    test('sprintin görevlerini parse eder', () async {
      final servis = ApiTaskService(
        _client({
          '/api/sprintler/3/gorevler': [
            _gorev(1, durum: 'Yapiliyor', oncelik: 'Yuksek'),
            _gorev(2, durum: 'Bitti', oncelik: 'Kritik', atanan: null),
          ],
        }),
      );

      final gorevler = await servis.getSprintTasks(3);

      expect(gorevler.map((t) => t.id), [1, 2]);
      expect(gorevler.first.status, TaskStatus.inProgress);
      expect(gorevler.first.priority, TaskPriority.high);
      expect(gorevler.first.assignedUserName, 'Gözde Sarı');
      expect(gorevler.last.status, TaskStatus.done);
      expect(gorevler.last.priority, TaskPriority.critical);
      expect(gorevler.last.assignedUserName, isNull);
    });

    test('olmayan sprint "Sprint bulunamadı" verir', () async {
      final servis = ApiTaskService(_client({}));

      await expectLater(
        servis.getSprintTasks(999),
        throwsA(_apiException('Sprint bulunamadı', 404)),
      );
    });

    test('proje görevlerini backlogOnly olmadan sorgusuz ister', () async {
      final istekler = <Uri>[];
      final servis = ApiTaskService(
        _client({
          '/api/projeler/1/gorevler': [_gorev(1), _gorev(2, sprintId: null)],
        }, istekler: istekler),
      );

      final gorevler = await servis.getProjectTasks(1);

      expect(gorevler, hasLength(2));
      expect(istekler.single.hasQuery, isFalse);
    });

    test('backlogOnly sadeceBacklog=true ile istenir', () async {
      final istekler = <Uri>[];
      final servis = ApiTaskService(
        _client({
          '/api/projeler/1/gorevler': [_gorev(2, sprintId: null)],
        }, istekler: istekler),
      );

      final gorevler = await servis.getProjectTasks(1, backlogOnly: true);

      expect(istekler.single.queryParameters, {'sadeceBacklog': 'true'});
      expect(gorevler.single.sprintId, isNull);
    });

    test('olmayan projenin görevleri "Proje bulunamadı" verir', () async {
      final servis = ApiTaskService(_client({}));

      await expectLater(
        servis.getProjectTasks(999),
        throwsA(_apiException('Proje bulunamadı', 404)),
      );
    });

    test(
      'filtre sorgu parametresi olarak, Türkçe karakter kodlanarak gider',
      () async {
        final istekler = <Uri>[];
        final servis = ApiTaskService(
          _client({
            '/api/projeler/1/gorevler': [_gorev(1, oncelik: 'Yuksek')],
          }, istekler: istekler),
        );

        final gorevler = await servis.getProjectTasks(
          1,
          filter: const TaskFilter(
            query: ' giriş ',
            priority: TaskPriority.high,
          ),
        );

        expect(gorevler.single.priority, TaskPriority.high);
        expect(istekler.single.path, '/api/projeler/1/gorevler');
        expect(istekler.single.query, 'arama=giri%C5%9F&oncelik=Yuksek');
      },
    );

    test("bütün filtre alanları web'deki parametre adlarıyla gider", () async {
      final istekler = <Uri>[];
      final servis = ApiTaskService(
        _client({'/api/projeler/1/gorevler': []}, istekler: istekler),
      );

      await servis.getProjectTasks(
        1,
        filter: const TaskFilter(
          query: 'oturum yönetimi',
          status: TaskStatus.testing,
          priority: TaskPriority.critical,
          assignedUserId: 'kullanici-1',
          backlogOnly: true,
        ),
      );

      expect(istekler.single.queryParameters, {
        'arama': 'oturum yönetimi',
        'durum': 'Test',
        'oncelik': 'Kritik',
        'atananKullaniciId': 'kullanici-1',
        'sadeceBacklog': 'true',
      });
    });

    test('boş filtre sorgu yazmaz, backlogOnly filtreyle birleşir', () async {
      final istekler = <Uri>[];
      final servis = ApiTaskService(
        _client({'/api/projeler/1/gorevler': []}, istekler: istekler),
      );

      await servis.getProjectTasks(1, filter: const TaskFilter(query: '  '));
      await servis.getProjectTasks(
        1,
        backlogOnly: true,
        filter: const TaskFilter(status: TaskStatus.todo),
      );

      expect(istekler[0].hasQuery, isFalse);
      expect(istekler[1].queryParameters, {
        'durum': 'Yapilacak',
        'sadeceBacklog': 'true',
      });
    });

    test('filtrede 400: sunucunun Türkçe mesajı gösterilir', () async {
      final servis = ApiTaskService(
        ApiClient(
          tokenProvider: () => 'token',
          baseUrl: _baseUrl,
          httpClient: MockClient(
            (_) async => http.Response.bytes(
              utf8.encode(
                jsonEncode({'status': 400, 'detail': 'Geçersiz öncelik.'}),
              ),
              400,
              headers: {'content-type': 'application/problem+json'},
            ),
          ),
        ),
      );

      await expectLater(
        servis.getProjectTasks(
          1,
          filter: const TaskFilter(priority: TaskPriority.low),
        ),
        throwsA(_apiException('Geçersiz öncelik.', 400)),
      );
    });

    test('filtrede 403: yetki hatası olduğu gibi iletilir', () async {
      final servis = ApiTaskService(
        _client({}, hatalar: {'/api/projeler/3/gorevler': 403}),
      );

      await expectLater(
        servis.getProjectTasks(3, filter: const TaskFilter(query: 'a')),
        throwsA(_apiException('Bu kayda erişim yetkin yok', 403)),
      );
    });

    test('tek görevi getirir', () async {
      final servis = ApiTaskService(
        _client({'/api/gorevler/7': _gorev(7, storyPoint: null)}),
      );

      final gorev = await servis.getTask(7);

      expect(gorev.id, 7);
      expect(gorev.title, 'Görev 7');
      expect(gorev.storyPoints, isNull);
    });

    test('olmayan görev "Görev bulunamadı" verir', () async {
      final servis = ApiTaskService(_client({}));

      await expectLater(
        servis.getTask(999),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });

    test('404 dışındaki hatalar olduğu gibi iletilir', () async {
      final servis = ApiTaskService(
        _client({}, hatalar: {'/api/gorevler/7': 403}),
      );

      await expectLater(
        servis.getTask(7),
        throwsA(
          isA<ApiException>().having((e) => e.isForbidden, 'isForbidden', true),
        ),
      );
    });
  });

  group('ApiTaskService.updateStatus', () {
    /// Her isteğe [durumKodu] ve [govde] ile cevap veren, istekleri
    /// [istekler]e kaydeden sahte sunucu.
    ApiTaskService servis(
      int durumKodu, {
      Object? govde,
      List<http.Request>? istekler,
    }) => ApiTaskService(
      ApiClient(
        tokenProvider: () => 'token',
        baseUrl: _baseUrl,
        httpClient: MockClient((request) async {
          istekler?.add(request);
          return http.Response.bytes(
            govde == null ? const [] : utf8.encode(jsonEncode(govde)),
            durumKodu,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );

    test('PATCH /api/gorevler/{id}/durum ile enum adını gönderir', () async {
      final istekler = <http.Request>[];

      final gorev = await servis(
        200,
        govde: _gorev(7, durum: 'Test'),
        istekler: istekler,
      ).updateStatus(7, TaskStatus.testing);

      final istek = istekler.single;
      expect(istek.method, 'PATCH');
      expect(istek.url.path, '/api/gorevler/7/durum');
      expect(jsonDecode(istek.body), {'durum': 'Test'});
      expect(gorev.id, 7);
      expect(gorev.status, TaskStatus.testing);
    });

    test('her durum API enum adıyla gönderilir', () async {
      const beklenen = {
        TaskStatus.todo: 'Yapilacak',
        TaskStatus.inProgress: 'Yapiliyor',
        TaskStatus.testing: 'Test',
        TaskStatus.done: 'Bitti',
      };

      for (final durum in beklenen.entries) {
        final istekler = <http.Request>[];
        await servis(
          200,
          govde: _gorev(1, durum: durum.value),
          istekler: istekler,
        ).updateStatus(1, durum.key);

        expect(jsonDecode(istekler.single.body), {'durum': durum.value});
      }
    });

    test('400: sunucunun Türkçe mesajı gösterilir', () async {
      await expectLater(
        servis(
          400,
          govde: {'status': 400, 'detail': 'Geçersiz görev durumu.'},
        ).updateStatus(7, TaskStatus.testing),
        throwsA(_apiException('Geçersiz görev durumu.', 400)),
      );
    });

    test('403: yetki hatası olduğu gibi iletilir', () async {
      await expectLater(
        servis(403).updateStatus(7, TaskStatus.testing),
        throwsA(_apiException('Bu kayda erişim yetkin yok', 403)),
      );
    });

    test('404: "Görev bulunamadı" verir', () async {
      await expectLater(
        servis(404).updateStatus(999, TaskStatus.testing),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('ApiTaskService ekleme, düzenleme, silme', () {
    /// İsteklere sırayla [cevaplar]daki (durum kodu, gövde) ile cevap veren,
    /// istekleri [istekler]e kaydeden sahte sunucu.
    ApiTaskService sirali(
      List<(int, Object?)> cevaplar, {
      required List<http.Request> istekler,
    }) => ApiTaskService(
      ApiClient(
        tokenProvider: () => 'token',
        baseUrl: _baseUrl,
        httpClient: MockClient((request) async {
          istekler.add(request);
          final (kod, govde) = cevaplar[istekler.length - 1];
          return http.Response.bytes(
            govde == null ? const [] : utf8.encode(jsonEncode(govde)),
            kod,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );

    test('createTask POST gövdesini API alan adlarıyla gönderir', () async {
      final istekler = <http.Request>[];

      final gorev =
          await sirali([
            (201, _gorev(40, sprintId: null, oncelik: 'Yuksek')),
          ], istekler: istekler).createTask(
            1,
            title: 'Yeni görev',
            description: 'Açıklama',
            priority: TaskPriority.high,
            storyPoints: 5,
            assignedUserId: 'gozde',
          );

      final istek = istekler.single;
      expect(istek.method, 'POST');
      expect(istek.url.path, '/api/projeler/1/gorevler');
      expect(jsonDecode(istek.body), {
        'baslik': 'Yeni görev',
        'aciklama': 'Açıklama',
        'oncelik': 'Yuksek',
        'storyPoint': 5,
        'atananKullaniciId': 'gozde',
      });
      expect(gorev.id, 40);
      expect(gorev.sprintId, isNull);
    });

    test(
      'sprintId verilince POST ardından PATCH .../sprint gönderir',
      () async {
        final istekler = <http.Request>[];

        final gorev =
            await sirali([
              (201, _gorev(41, sprintId: null)),
              (200, _gorev(41, sprintId: 3)),
            ], istekler: istekler).createTask(
              1,
              title: 'Sprint görevi',
              priority: TaskPriority.medium,
              sprintId: 3,
            );

        expect(istekler.map((r) => '${r.method} ${r.url.path}').toList(), [
          'POST /api/projeler/1/gorevler',
          'PATCH /api/gorevler/41/sprint',
        ]);
        expect(jsonDecode(istekler[1].body), {'sprintId': 3});
        expect(gorev.sprintId, 3);
      },
    );

    test('createTask 400: sunucunun Türkçe mesajı gösterilir', () async {
      await expectLater(
        sirali([
          (400, {'detail': 'Başlık zorunludur.'}),
        ], istekler: []).createTask(1, title: '', priority: TaskPriority.low),
        throwsA(_apiException('Başlık zorunludur.', 400)),
      );
    });

    test('createTask 404: "Proje bulunamadı" verir', () async {
      await expectLater(
        sirali([
          (404, null),
        ], istekler: []).createTask(99, title: 'X', priority: TaskPriority.low),
        throwsA(_apiException('Proje bulunamadı', 404)),
      );
    });

    test('updateTask PUT gövdesinde durumu da gönderir', () async {
      final istekler = <http.Request>[];
      final gorev = Task.fromJson(_gorev(7));

      await sirali([
        (200, _gorev(7, durum: 'Test')),
      ], istekler: istekler).updateTask(
        gorev.copyWith(
          title: 'Yeni başlık',
          status: TaskStatus.testing,
          priority: TaskPriority.critical,
        ),
      );

      final istek = istekler.single;
      expect(istek.method, 'PUT');
      expect(istek.url.path, '/api/gorevler/7');
      expect(jsonDecode(istek.body), {
        'baslik': 'Yeni başlık',
        'aciklama': null,
        'oncelik': 'Kritik',
        'durum': 'Test',
        'storyPoint': 5,
        'atananKullaniciId': 'kullanici-1',
      });
    });

    test('updateTask 404: "Görev bulunamadı" verir', () async {
      await expectLater(
        sirali([
          (404, null),
        ], istekler: []).updateTask(Task.fromJson(_gorev(7))),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });

    test('deleteTask DELETE gönderir, 204 başarılıdır', () async {
      final istekler = <http.Request>[];

      await sirali([(204, null)], istekler: istekler).deleteTask(7);

      expect(istekler.single.method, 'DELETE');
      expect(istekler.single.url.path, '/api/gorevler/7');
    });

    test('deleteTask 404: "Görev bulunamadı" verir', () async {
      await expectLater(
        sirali([(404, null)], istekler: []).deleteTask(7),
        throwsA(_apiException('Görev bulunamadı', 404)),
      );
    });
  });

  group('ApiTaskService.getMyTasks', () {
    /// Her isteğe [durumKodu] ve [govde] ile cevap veren, istenen adresleri
    /// [adresler]e kaydeden sahte sunucu.
    ApiTaskService servis(
      int durumKodu, {
      Object? govde,
      List<Uri>? adresler,
    }) => ApiTaskService(
      ApiClient(
        tokenProvider: () => 'token',
        baseUrl: _baseUrl,
        httpClient: MockClient((request) async {
          adresler?.add(request.url);
          return http.Response.bytes(
            govde == null ? const [] : utf8.encode(jsonEncode(govde)),
            durumKodu,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );

    test('varsayılan istek yalnızca sadeceAcik=true gönderir', () async {
      final adresler = <Uri>[];

      final gorevler = await servis(
        200,
        govde: [
          _gorev(1),
          _gorev(2, durum: 'Test'),
        ],
        adresler: adresler,
      ).getMyTasks();

      expect(adresler.single.path, '/api/gorevlerim');
      expect(adresler.single.queryParameters, {'sadeceAcik': 'true'});
      expect(gorevler.map((t) => t.id), [1, 2]);
    });

    test('durum ve proje verilince sadeceAcik yazılmaz', () async {
      final adresler = <Uri>[];

      await servis(
        200,
        govde: [],
        adresler: adresler,
      ).getMyTasks(status: TaskStatus.inProgress, projectId: 2);

      expect(adresler.single.queryParameters, {
        'durum': 'Yapiliyor',
        'projeId': '2',
      });
    });

    test('"Tümü" için sadeceAcik=false gönderir', () async {
      final adresler = <Uri>[];

      await servis(
        200,
        govde: [],
        adresler: adresler,
      ).getMyTasks(openOnly: false);

      expect(adresler.single.queryParameters, {'sadeceAcik': 'false'});
    });

    test('400: sunucunun Türkçe mesajı iletilir', () async {
      await expectLater(
        servis(
          400,
          govde: {'detail': 'Geçersiz durum.'},
        ).getMyTasks(status: TaskStatus.done),
        throwsA(_apiException('Geçersiz durum.', 400)),
      );
    });

    test('403: yetki hatası olduğu gibi iletilir', () async {
      await expectLater(
        servis(403).getMyTasks(projectId: 9),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'kod', 403)),
      );
    });
  });
}
