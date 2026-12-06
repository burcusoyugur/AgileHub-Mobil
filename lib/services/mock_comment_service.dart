import 'package:flutter/foundation.dart';

import '../data/sample_data.dart';
import '../models/comment.dart';
import 'api_exception.dart';
import 'comment_service.dart';

/// [SampleData] görevleriyle çalışan SAHTE yorum servisi.
///
/// Sahte modda giriş yapan kullanıcı her zaman demo kullanıcısıdır; eklenen
/// yorumlar onun adına yazılır ve yalnızca onun yorumları silinebilir.
class MockCommentService implements CommentService {
  final Duration delay;

  const MockCommentService({this.delay = const Duration(milliseconds: 500)});

  static const _demoUserName = 'Demo Kullanıcı';

  /// Bugünden [days] gün önce, saat 11:00 (web'deki demo yorumları gibi).
  static DateTime _daysAgo(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - days, 11);
  }

  /// Uygulama açılırken hazır gelen yorumlar.
  static List<Comment> _initialComments() => [
    Comment(
      id: 1,
      taskId: 7,
      userId: 'erkim',
      userName: 'Erkim Berk Ünsal',
      content: "Listeleme uçları main'de, /api/projeler en yeni projeyi önce döndürüyor.",
      createdAt: _daysAgo(3),
    ),
    Comment(
      id: 2,
      taskId: 7,
      userId: SampleData.demoUserId,
      userName: _demoUserName,
      content: 'Teşekkürler, yarın gerçek veriyle deniyorum.',
      createdAt: _daysAgo(2),
    ),
    Comment(
      id: 3,
      taskId: 4,
      userId: 'burcu',
      userName: 'Burcu Soyuğur',
      content:
          'Boş şifrede hata mesajı iki kez görünüyor, kontrol edebilir misin?',
      createdAt: _daysAgo(1),
    ),
  ];

  /// Sınıf `const` olduğu için yorumlar nesnede değil sınıf düzeyinde
  /// tutulur; uygulama açık kaldıkça eklenen ve silinen yorumlar korunur.
  static List<Comment> _comments = _initialComments();
  static int _nextId = 1000;

  /// Testler birbirini etkilemesin diye yorumları ilk hâline döndürür.
  @visibleForTesting
  static void reset() {
    _comments = _initialComments();
    _nextId = 1000;
  }

  void _ensureTaskExists(int taskId) {
    if (!SampleData.tasks.any((t) => t.id == taskId)) {
      throw const ApiException('Görev bulunamadı', statusCode: 404);
    }
  }

  @override
  Future<List<Comment>> getComments(int taskId) async {
    await Future.delayed(delay);
    _ensureTaskExists(taskId);
    return _comments.where((c) => c.taskId == taskId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<Comment> addComment(int taskId, String content) async {
    await Future.delayed(delay);
    _ensureTaskExists(taskId);
    // Sunucudaki kurallarla aynı mesajlar.
    final text = content.trim();
    if (text.isEmpty) {
      throw const ApiException('Yorum boş olamaz.', statusCode: 400);
    }
    if (text.length > 2000) {
      throw const ApiException(
        'Yorum en fazla 2000 karakter olabilir.',
        statusCode: 400,
      );
    }
    final comment = Comment(
      id: _nextId++,
      taskId: taskId,
      userId: SampleData.demoUserId,
      userName: _demoUserName,
      content: text,
      createdAt: DateTime.now(),
    );
    _comments.add(comment);
    return comment;
  }

  @override
  Future<void> deleteComment(int commentId) async {
    await Future.delayed(delay);
    final index = _comments.indexWhere((c) => c.id == commentId);
    if (index == -1) {
      throw const ApiException('Yorum bulunamadı', statusCode: 404);
    }
    if (_comments[index].userId != SampleData.demoUserId) {
      throw const ApiException(
        'Bu yorumu yalnızca yazan silebilir',
        statusCode: 403,
      );
    }
    _comments.removeAt(index);
  }
}
