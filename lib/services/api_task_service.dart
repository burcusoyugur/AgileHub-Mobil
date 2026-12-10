import '../models/task.dart';
import '../models/task_filter.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'task_service.dart';

/// [TaskService]'in ortak API ile çalışan gerçek uygulaması.
///
/// Uçlar: `GET /api/sprintler/{id}/gorevler`,
/// `GET /api/projeler/{projeId}/gorevler?arama=&durum=&oncelik=&atananKullaniciId=&sadeceBacklog=`,
/// `GET /api/gorevler/{id}`, `PATCH /api/gorevler/{id}/durum`,
/// `POST /api/projeler/{projeId}/gorevler`, `PATCH /api/gorevler/{id}/sprint`,
/// `PUT /api/gorevler/{id}`, `DELETE /api/gorevler/{id}`, `GET /api/gorevlerim`.
class ApiTaskService implements TaskService {
  final ApiClient _client;

  const ApiTaskService(this._client);

  @override
  Future<List<Task>> getSprintTasks(int sprintId) async {
    final List<dynamic> json;
    try {
      json = await _client.get(
        '/api/sprintler/$sprintId/gorevler',
      ) as List<dynamic>;
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Sprint bulunamadı', statusCode: 404);
      }
      rethrow;
    }
    return _parse(json);
  }

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) async {
    final query = (backlogOnly ? filter.copyWith(backlogOnly: true) : filter)
        .toQueryParameters();
    // Uri, Türkçe karakterleri ve boşlukları sorguda doğru kodlar.
    final path = Uri(
      path: '/api/projeler/$projectId/gorevler',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
    final List<dynamic> json;
    try {
      json = await _client.get(path) as List<dynamic>;
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Proje bulunamadı', statusCode: 404);
      }
      rethrow;
    }
    return _parse(json);
  }

  @override
  Future<Task> getTask(int id) async {
    try {
      final json = await _client.get('/api/gorevler/$id');
      return Task.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      // Sahte servisle aynı metin görünsün diye.
      if (e.isNotFound) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      rethrow;
    }
  }

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) async {
    try {
      // Gövde: { "durum": "Yapiliyor" } (API'deki enum adı). Cevap güncel görev.
      final json = await _client.patch('/api/gorevler/$taskId/durum', {
        'durum': status.apiValue,
      });
      return Task.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      rethrow;
    }
  }

  @override
  Future<Task> createTask(
    int projectId, {
    required String title,
    String? description,
    required TaskPriority priority,
    int? storyPoints,
    String? assignedUserId,
    int? sprintId,
  }) async {
    final Task created;
    try {
      final json = await _client.post('/api/projeler/$projectId/gorevler', {
        'baslik': title,
        'aciklama': description,
        'oncelik': priority.apiValue,
        'storyPoint': storyPoints,
        'atananKullaniciId': assignedUserId,
      });
      created = Task.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Proje bulunamadı', statusCode: 404);
      }
      rethrow;
    }
    if (sprintId == null) return created;

    // API yeni görevi her zaman backlog'a ekler; sprint ayrı istekle atanır.
    try {
      final json = await _client.patch('/api/gorevler/${created.id}/sprint', {
        'sprintId': sprintId,
      });
      return Task.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      rethrow;
    }
  }

  @override
  Future<Task> updateTask(Task task) async {
    try {
      final json = await _client.put('/api/gorevler/${task.id}', {
        'baslik': task.title,
        'aciklama': task.description,
        'oncelik': task.priority.apiValue,
        'durum': task.status.apiValue,
        'storyPoint': task.storyPoints,
        'atananKullaniciId': task.assignedUserId,
      });
      return Task.fromJson(json as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteTask(int taskId) async {
    try {
      await _client.delete('/api/gorevler/$taskId');
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      rethrow;
    }
  }

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) async {
    // Boş parametreler yazılmaz; durum verilince sunucu sadeceAcik'e bakmaz.
    final query = <String, String>{
      if (status != null) 'durum': status.apiValue,
      if (projectId != null) 'projeId': '$projectId',
      if (status == null) 'sadeceAcik': '$openOnly',
    };
    final path = Uri(
      path: '/api/gorevlerim',
      queryParameters: query,
    ).toString();
    final json = await _client.get(path) as List<dynamic>;
    return _parse(json);
  }

  List<Task> _parse(List<dynamic> json) =>
      json.map((e) => Task.fromJson(e as Map<String, dynamic>)).toList();
}
