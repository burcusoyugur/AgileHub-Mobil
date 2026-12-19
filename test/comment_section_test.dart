import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:agilehub_mobil/models/comment.dart';
import 'package:agilehub_mobil/models/user.dart';
import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/services/api_exception.dart';
import 'package:agilehub_mobil/services/comment_service.dart';
import 'package:agilehub_mobil/theme/app_theme.dart';
import 'package:agilehub_mobil/utils/formatters.dart';
import 'package:agilehub_mobil/widgets/comment_section.dart';

const _me = User(
  id: 'ben',
  email: 'ben@agilehub.local',
  firstName: 'Demo',
  lastName: 'Kullanıcı',
);

/// Giriş yapmış kullanıcıyı sabit döndüren oturum.
class _FakeAuth extends AuthProvider {
  @override
  User? get currentUser => _me;
}

/// Yorumları bellekte tutan sahte servis; çağrıları kaydeder.
class _FakeCommentService implements CommentService {
  final List<Comment> comments;
  Object? loadError;
  final List<String> added = [];
  final List<int> deleted = [];
  int _nextId = 100;

  _FakeCommentService(List<Comment> comments, {this.loadError})
    : comments = [...comments];

  @override
  Future<List<Comment>> getComments(int taskId) async {
    final error = loadError;
    if (error != null) throw error;
    return [...comments];
  }

  @override
  Future<Comment> addComment(int taskId, String content) async {
    added.add(content);
    final comment = _comment(_nextId++, content: content, userId: _me.id);
    comments.add(comment);
    return comment;
  }

  @override
  Future<void> deleteComment(int commentId) async {
    deleted.add(commentId);
    comments.removeWhere((c) => c.id == commentId);
  }
}

Comment _comment(
  int id, {
  String content = 'Yorum metni',
  String userId = 'gozde',
  String? userName,
}) {
  return Comment(
    id: id,
    taskId: 7,
    userId: userId,
    userName: userName ?? (userId == _me.id ? _me.fullName : 'Gözde Sarı'),
    content: content,
    createdAt: DateTime(2026, 12, 1, 11),
  );
}

Future<void> _pump(WidgetTester tester, _FakeCommentService service) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _FakeAuth()),
        Provider<CommentService>.value(value: service),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: const [CommentSection(taskId: 7)],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _deleteButtonOf(String content) => find.descendant(
  of: find.ancestor(of: find.text(content), matching: find.byType(Row)).last,
  matching: find.widgetWithText(TextButton, 'Sil'),
);

void main() {
  testWidgets('yorumları adı, baş harfi, tarihi ve metniyle listeler', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeCommentService([
        _comment(1, content: 'Birinci satır\nikinci satır'),
        _comment(2, content: 'Benim yorumum', userId: _me.id),
      ]),
    );

    expect(find.text('Yorumlar (2)'), findsOneWidget);
    expect(find.text('Gözde Sarı'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('Demo Kullanıcı'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    expect(find.text(formatDate(DateTime(2026, 12, 1))), findsNWidgets(2));
    // Satır sonu korunur.
    expect(find.text('Birinci satır\nikinci satır'), findsOneWidget);
  });

  testWidgets('yorum yoksa boş durum mesajı görünür', (tester) async {
    await _pump(tester, _FakeCommentService([]));

    expect(find.text('Yorumlar (0)'), findsOneWidget);
    expect(find.text('Henüz yorum yok. İlk yorumu sen yaz.'), findsOneWidget);
    // Boşken de yorum yazılabilir.
    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('yükleme hatasında "Tekrar dene" yeniden yükler', (tester) async {
    final service = _FakeCommentService([
      _comment(1),
    ], loadError: const ApiException('Sunucuya ulaşılamadı'));
    await _pump(tester, service);

    expect(find.text('Sunucuya ulaşılamadı'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);

    service.loadError = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Yorumlar (1)'), findsOneWidget);
    expect(find.text('Yorum metni'), findsOneWidget);
  });

  testWidgets('yorum eklenince listeye eklenir ve kutu temizlenir', (
    tester,
  ) async {
    final service = _FakeCommentService([_comment(1)]);
    await _pump(tester, service);

    await tester.enterText(find.byType(TextFormField), '  Yeni yorum  ');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(service.added, ['Yeni yorum']);
    expect(find.text('Yorumlar (2)'), findsOneWidget);
    expect(find.text('Yeni yorum'), findsOneWidget);
    final field = tester.widget<TextFormField>(find.byType(TextFormField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('boş yorumda doğrulama mesajı çıkar, servis çağrılmaz', (
    tester,
  ) async {
    final service = _FakeCommentService([]);
    await _pump(tester, service);

    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(find.text('Yorum boş olamaz'), findsOneWidget);
    expect(service.added, isEmpty);
  });

  testWidgets('"Sil" yalnızca kendi yorumunda görünür', (tester) async {
    await _pump(
      tester,
      _FakeCommentService([
        _comment(1, content: 'Başkasının yorumu'),
        _comment(2, content: 'Benim yorumum', userId: _me.id),
      ]),
    );

    expect(find.widgetWithText(TextButton, 'Sil'), findsOneWidget);
    expect(_deleteButtonOf('Benim yorumum'), findsOneWidget);
    expect(_deleteButtonOf('Başkasının yorumu'), findsNothing);
  });

  testWidgets('silme onaylanınca yorum listeden kalkar', (tester) async {
    final service = _FakeCommentService([
      _comment(1, content: 'Benim yorumum', userId: _me.id),
    ]);
    await _pump(tester, service);

    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu yorum silinsin mi? Bu işlem geri alınamaz.'),
      findsOneWidget,
    );

    // Önce vazgeç: hiçbir şey silinmez.
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    expect(find.text('Benim yorumum'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Sil')),
    );
    await tester.pumpAndSettle();

    expect(service.deleted, [1]);
    expect(find.text('Benim yorumum'), findsNothing);
    expect(find.text('Yorum silindi'), findsOneWidget);
    expect(find.text('Henüz yorum yok. İlk yorumu sen yaz.'), findsOneWidget);
  });

  testWidgets('360 px genişlikte uzun ad ve metinle taşma olmaz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      _FakeCommentService([
        _comment(
          1,
          userId: _me.id,
          userName: 'Çok Uzun Adlı Bir Kullanıcı Soyadı Daha Uzun',
          content: 'Uzun bir yorum metni ' * 20,
        ),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(TextButton, 'Sil'), findsOneWidget);
  });

  for (final textScale in [1.5, 2.0]) {
    testWidgets('yazı boyutu $textScale iken kendi yorumunda taşma olmaz', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(
        tester,
        _FakeCommentService([
          _comment(2, content: 'Benim yorumum', userId: _me.id),
        ]),
      );

      // Ad, tarih ve "Sil" tek satıra sığmayınca tarih alta iner.
      expect(tester.takeException(), isNull);
      expect(find.text(formatDate(DateTime(2026, 12, 1))), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Sil'), findsOneWidget);
      // Ad, "Sil"e kadar bütün yeri kullanır; araya boşluk girip ad gereksiz
      // yere kısalmaz.
      final nameRight = tester.getTopRight(find.text(_me.fullName)).dx;
      final deleteLeft = tester
          .getTopLeft(find.widgetWithText(TextButton, 'Sil'))
          .dx;
      expect(deleteLeft - nameRight, lessThan(1));
    });
  }

  testWidgets('kendi yorumundaki "Sil" düğmesinin dokunma alanı en az 48 dp', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeCommentService([
        _comment(2, content: 'Benim yorumum', userId: _me.id),
      ]),
    );

    // compact yoğunluk bu alanı 40 dp'ye düşürüyordu.
    expect(
      tester.getSize(find.widgetWithText(TextButton, 'Sil')).height,
      greaterThanOrEqualTo(48),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
