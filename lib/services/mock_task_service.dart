import 'package:flutter/foundation.dart';

import '../data/sample_data.dart';
import '../models/task.dart';
import '../models/task_filter.dart';
import 'api_exception.dart';
import 'task_service.dart';

/// [SampleData] ile çalışan SAHTE görev servisi.
class MockTaskService implements TaskService {
  final Duration delay;

  const MockTaskService({this.delay = const Duration(milliseconds: 500)});

  /// Sahte modda değiştirilen durumlar (görev id → yeni durum).
  ///
  /// Sınıf `const` olduğu için değişiklik nesnede değil sınıf düzeyinde
  /// tutulur; uygulama açık kaldıkça pano yenilense de yeni durum korunur.
  /// [SampleData] hiç değişmez.
  static final Map<int, TaskStatus> _statusOverrides = {};

  /// Sahte modda eklenen ve düzenlenen görevler (görev id → görevin son hâli).
  static final Map<int, Task> _edits = {};

  /// Sahte modda silinen görevlerin id'leri.
  static final Set<int> _deleted = {};

  /// Eklenen görevlerin id'leri örnek veriyle karışmasın diye buradan başlar.
  static const int _firstNewId = 10000;
  static int _nextId = _firstNewId;

  /// Testler birbirini etkilemesin diye sahte moddaki bütün değişiklikleri
  /// (durum, ekleme, düzenleme, silme) siler.
  @visibleForTesting
  static void resetStatusOverrides() {
    _statusOverrides.clear();
    _edits.clear();
    _deleted.clear();
    _nextId = _firstNewId;
  }

  /// Görevin düzenlenmiş hâlini ve sonradan yapılmış durum değişikliğini
  /// uygular.
  Task _withOverride(Task task) {
    final edited = _edits[task.id] ?? task;
    final status = _statusOverrides[task.id];
    return status == null ? edited : edited.copyWith(status: status);
  }

  /// Silinmemiş bütün görevler: önce örnek veri, sonra sahte modda eklenenler.
  Iterable<Task> get _allTasks sync* {
    for (final task in SampleData.tasks) {
      if (!_deleted.contains(task.id)) yield _withOverride(task);
    }
    for (final task in _edits.values) {
      if (task.id >= _firstNewId && !_deleted.contains(task.id)) {
        yield _withOverride(task);
      }
    }
  }

  Task _find(int id) {
    for (final task in _allTasks) {
      if (task.id == id) return task;
    }
    throw const ApiException('Görev bulunamadı', statusCode: 404);
  }

  @override
  Future<List<Task>> getSprintTasks(int sprintId) async {
    await Future.delayed(delay);
    // API'de olmayan sprintin görevleri istenirse 404 döner.
    if (!SampleData.sprints.any((s) => s.id == sprintId)) {
      throw const ApiException('Sprint bulunamadı', statusCode: 404);
    }
    return _allTasks.where((t) => t.sprintId == sprintId).toList();
  }

  @override
  Future<List<Task>> getProjectTasks(
    int projectId, {
    bool backlogOnly = false,
    TaskFilter filter = TaskFilter.none,
  }) async {
    await Future.delayed(delay);
    if (!SampleData.projects.any((p) => p.id == projectId)) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    final effective = backlogOnly ? filter.copyWith(backlogOnly: true) : filter;
    return _allTasks
        .where((t) => t.projectId == projectId && effective.matches(t))
        .toList();
  }

  @override
  Future<Task> getTask(int id) async {
    await Future.delayed(delay);
    return _find(id);
  }

  @override
  Future<Task> updateStatus(int taskId, TaskStatus status) async {
    await Future.delayed(delay);
    final task = _find(taskId);
    _statusOverrides[taskId] = status;
    return task.copyWith(status: status);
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
    await Future.delayed(delay);
    if (!SampleData.projects.any((p) => p.id == projectId)) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    _checkRules(title, storyPoints);
    if (sprintId != null &&
        !SampleData.sprints.any(
          (s) => s.id == sprintId && s.projectId == projectId,
        )) {
      throw const ApiException('Sprint bu projeye ait değil', statusCode: 400);
    }

    final task = Task(
      id: _nextId++,
      projectId: projectId,
      sprintId: sprintId,
      title: title.trim(),
      description: _blankToNull(description),
      status: TaskStatus.todo,
      priority: priority,
      storyPoints: storyPoints,
      assignedUserId: assignedUserId,
      assignedUserName: _userName(assignedUserId),
      createdAt: DateTime.now(),
    );
    _edits[task.id] = task;
    return task;
  }

  @override
  Future<Task> updateTask(Task task) async {
    await Future.delayed(delay);
    final current = _find(task.id);
    _checkRules(task.title, task.storyPoints);

    // Sprint, proje ve oluşturulma tarihi formdan değişmez.
    final updated = Task(
      id: current.id,
      projectId: current.projectId,
      sprintId: current.sprintId,
      title: task.title.trim(),
      description: _blankToNull(task.description),
      status: task.status,
      priority: task.priority,
      storyPoints: task.storyPoints,
      assignedUserId: task.assignedUserId,
      assignedUserName: _userName(task.assignedUserId),
      createdAt: current.createdAt,
    );
    _edits[task.id] = updated;
    // Formdaki durum, daha önce panodan yapılan değişikliğin yerini alır.
    _statusOverrides.remove(task.id);
    return updated;
  }

  @override
  Future<List<Task>> getMyTasks({
    TaskStatus? status,
    int? projectId,
    bool openOnly = true,
  }) async {
    await Future.delayed(delay);
    if (projectId != null &&
        !SampleData.projects.any((p) => p.id == projectId)) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    final tasks = _allTasks.where((t) {
      if (t.assignedUserId != SampleData.demoUserId) return false;
      if (projectId != null && t.projectId != projectId) return false;
      if (status != null) return t.status == status;
      return !openOnly || t.status != TaskStatus.done;
    }).toList()..sort(compareMyTasks);
    return tasks;
  }

  /// Görevlerim sıralaması; web'deki `/api/gorevlerim` ile aynı.
  @visibleForTesting
  static int compareMyTasks(Task a, Task b) {
    const order = [
      TaskStatus.inProgress,
      TaskStatus.testing,
      TaskStatus.todo,
      TaskStatus.done,
    ];
    final byStatus = order.indexOf(a.status).compareTo(order.indexOf(b.status));
    if (byStatus != 0) return byStatus;
    // Öncelik sırası düşükten kritiğe; yüksek öncelik önce gelsin.
    final byPriority = b.priority.index.compareTo(a.priority.index);
    if (byPriority != 0) return byPriority;
    final byDate = a.createdAt.compareTo(b.createdAt);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  }

  @override
  Future<void> deleteTask(int taskId) async {
    await Future.delayed(delay);
    _find(taskId);
    _deleted.add(taskId);
  }

  /// Web'deki sunucu kurallarının aynısı.
  static void _checkRules(String title, int? storyPoints) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw const ApiException('Başlık boş olamaz', statusCode: 400);
    }
    if (trimmed.length > 300) {
      throw const ApiException(
        'Başlık en fazla 300 karakter olabilir',
        statusCode: 400,
      );
    }
    if (storyPoints != null && (storyPoints < 0 || storyPoints > 100)) {
      throw const ApiException(
        'Story point 0 ile 100 arasında olmalı',
        statusCode: 400,
      );
    }
  }

  static String? _blankToNull(String? text) {
    final trimmed = text?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String? _userName(String? userId) {
    if (userId == null) return null;
    for (final user in SampleData.users) {
      if (user.id == userId) return user.fullName;
    }
    return null;
  }
}
