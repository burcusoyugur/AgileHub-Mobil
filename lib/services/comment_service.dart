import '../models/comment.dart';

/// Görev yorumlarını getiren, ekleyen ve silen servis. Hata durumunda
/// `ApiException` fırlatılır.
abstract class CommentService {
  /// Görevin yorumları, eskiden yeniye. Görev yoksa (404) ya da kullanıcı
  /// projenin üyesi değilse (403) `ApiException` fırlatır.
  Future<List<Comment>> getComments(int taskId);

  /// Göreve giriş yapan kullanıcı adına yorum ekler ve eklenen yorumu
  /// döndürür. Yorum boşsa ya da 2000 karakterden uzunsa 400 fırlatır.
  Future<Comment> addComment(int taskId, String content);

  /// Yorumu siler. Yorumu yalnızca yazan silebilir (403); yorum yoksa 404.
  Future<void> deleteComment(int commentId);
}
