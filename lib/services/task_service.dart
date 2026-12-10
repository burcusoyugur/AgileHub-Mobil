import '../models/task.dart';
import '../models/task_filter.dart';

/// Görevleri getiren servis. Hata durumunda `ApiException` fırlatılır.
abstract class TaskService {
  /// Sprintteki görevler. Sprint yoksa ya da kullanıcı üye değilse
  /// `ApiException` fırlatır.
  Future<List<Task>> getSprintTasks(int sprintId);

  /// Projenin görevleri; [filter] ile arama ve süzme sunucuda yapılır.
  /// [backlogOnly] (eski kullanım) ya da `filter.backlogOnly` true ise
  /// yalnızca sprinte atanmamış görevler gelir.
  ///
  /// Proje yoksa (404), kullanıcı üye değilse (403) ya da filtre geçersizse
  /// (400, sunucunun Türkçe mesajıyla) `ApiException` fırlatır.
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  });

  /// Görev yoksa ya da kullanıcı projenin üyesi değilse `ApiException`
  /// fırlatır.
  Future<Task> getTask(int id);

  /// Görevin durumunu değiştirir ve güncel görevi döndürür.
  ///
  /// Görev yoksa (404), kullanıcı üye değilse (403) ya da durum geçersizse
  /// (400) `ApiException` fırlatır.
  Future<Task> updateStatus(int taskId, TaskStatus status);

  /// Yeni görev ekler ve eklenen görevi döndürür. [sprintId] verilirse görev
  /// o sprinte de atanır; verilmezse backlog'da kalır.
  ///
  /// Proje yoksa (404), kullanıcı üye değilse (403) ya da bilgiler geçersizse
  /// (400, sunucunun Türkçe mesajıyla) `ApiException` fırlatır.
  Future<Task> createTask(
    int projectId, {
    required String title,
    String? description,
    required TaskPriority priority,
    int? storyPoints,
    String? assignedUserId,
    int? sprintId,
  });

  /// Görevin başlık, açıklama, öncelik, durum, story point ve atanan kişisini
  /// günceller ve güncel görevi döndürür. Sprint değişmez.
  Future<Task> updateTask(Task task);

  /// Görevi siler. Görev yoksa (404) ya da kullanıcı üye değilse (403)
  /// `ApiException` fırlatır.
  Future<void> deleteTask(int taskId);

  /// Giriş yapan kullanıcıya atanmış görevler (yalnızca üyesi olduğu
  /// projelerden). [status] verilirse [openOnly] yok sayılır; verilmezse
  /// [openOnly] true iken "Bitti" olmayan görevler gelir. [projectId] verilirse
  /// yalnızca o projenin görevleri gelir.
  ///
  /// Sıralama: Yapılıyor, Test, Yapılacak, Bitti; aynı durumda önce yüksek
  /// öncelik, sonra eski görev.
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  });
}
