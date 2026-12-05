import '../models/comment.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'comment_service.dart';

/// [CommentService]'in ortak API ile çalışan gerçek uygulaması.
///
/// Uçlar: `GET /api/gorevler/{gorevId}/yorumlar`,
/// `POST /api/gorevler/{gorevId}/yorumlar`, `DELETE /api/yorumlar/{id}`.
class ApiCommentService implements CommentService {
  final ApiClient _client;

  const ApiCommentService(this._client);

  @override
  Future<List<Comment>> getComments(int taskId) async {
    final List<dynamic> json;
    try {
      json =
          await _client.get('/api/gorevler/$taskId/yorumlar') as List<dynamic>;
    } on ApiException catch (e) {
      throw _taskNotFound(e);
    }
    return json
        .map((e) => Comment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Comment> addComment(int taskId, String content) async {
    try {
      // Gövde: { "metin": "..." }. Cevap 201 + eklenen yorum.
      final json = await _client.post('/api/gorevler/$taskId/yorumlar', {
        'metin': content,
      });
      return Comment.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      throw _taskNotFound(e);
    }
  }

  @override
  Future<void> deleteComment(int commentId) async {
    try {
      await _client.delete('/api/yorumlar/$commentId');
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Yorum bulunamadı', statusCode: 404);
      }
      if (e.isForbidden) {
        throw const ApiException(
          'Bu yorumu yalnızca yazan silebilir',
          statusCode: 403,
        );
      }
      rethrow;
    }
  }

  /// 404'ü sahte servisle aynı metne çevirir, diğer hataları olduğu gibi bırakır.
  ApiException _taskNotFound(ApiException e) => e.isNotFound
      ? const ApiException('Görev bulunamadı', statusCode: 404)
      : e;
}
