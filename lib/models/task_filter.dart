import 'task.dart';

/// Proje görevleri listesindeki arama ve süzme seçenekleri.
///
/// Gerçek modda süzme sunucuda yapılır ([toQueryParameters] →
/// `GET /api/projeler/{id}/gorevler?...`); sahte servisler aynı kuralı
/// [matches] ile uygular.
class TaskFilter {
  /// Başlıkta veya açıklamada aranan metin.
  final String? query;
  final TaskStatus? status;
  final TaskPriority? priority;
  final String? assignedUserId;

  /// Yalnızca sprinte atanmamış görevler.
  final bool backlogOnly;

  const TaskFilter({
    this.query,
    this.status,
    this.priority,
    this.assignedUserId,
    this.backlogOnly = false,
  });

  static const none = TaskFilter();

  /// Baştaki ve sondaki boşluklar atılmış arama; boşsa `null`.
  String? get trimmedQuery {
    final trimmed = query?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Hiçbir filtre seçili değilse true. Boşluktan ibaret arama boş sayılır.
  bool get isEmpty =>
      trimmedQuery == null &&
      status == null &&
      priority == null &&
      assignedUserId == null &&
      !backlogOnly;

  /// Değeri `null`'a çekmek için `clear...` bayrakları kullanılır.
  TaskFilter copyWith({
    String? query,
    TaskStatus? status,
    TaskPriority? priority,
    String? assignedUserId,
    bool? backlogOnly,
    bool clearQuery = false,
    bool clearStatus = false,
    bool clearPriority = false,
    bool clearAssignedUser = false,
  }) {
    return TaskFilter(
      query: clearQuery ? null : (query ?? this.query),
      status: clearStatus ? null : (status ?? this.status),
      priority: clearPriority ? null : (priority ?? this.priority),
      assignedUserId: clearAssignedUser
          ? null
          : (assignedUserId ?? this.assignedUserId),
      backlogOnly: backlogOnly ?? this.backlogOnly,
    );
  }

  /// Web API'nin sorgu parametreleri. Boş olanlar yazılmaz.
  Map<String, String> toQueryParameters() => {
    'arama': ?trimmedQuery,
    if (status case final s?) 'durum': s.apiValue,
    if (priority case final p?) 'oncelik': p.apiValue,
    'atananKullaniciId': ?assignedUserId,
    if (backlogOnly) 'sadeceBacklog': 'true',
  };

  /// Görev bu filtreye uyuyor mu? Arama büyük/küçük harf duyarsızdır.
  bool matches(Task task) {
    if (status != null && task.status != status) return false;
    if (priority != null && task.priority != priority) return false;
    if (assignedUserId != null && task.assignedUserId != assignedUserId) {
      return false;
    }
    if (backlogOnly && task.sprintId != null) return false;

    final q = trimmedQuery;
    if (q == null) return true;
    final needle = _lower(q);
    return _lower(task.title).contains(needle) ||
        _lower(task.description ?? '').contains(needle);
  }

  /// Dart'ın `toLowerCase`'i Türkçeyi bilmez ("İ" → "i̇"). Hem "GİRİŞ" ile
  /// "giriş" hem "API" ile "api" eşleşsin diye i'nin bütün biçimleri tek
  /// harfe indirilir.
  static String _lower(String text) => text
      .replaceAll('İ', 'i')
      .replaceAll('I', 'i')
      .replaceAll('ı', 'i')
      .toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is TaskFilter &&
      other.query == query &&
      other.status == status &&
      other.priority == priority &&
      other.assignedUserId == assignedUserId &&
      other.backlogOnly == backlogOnly;

  @override
  int get hashCode =>
      Object.hash(query, status, priority, assignedUserId, backlogOnly);
}
