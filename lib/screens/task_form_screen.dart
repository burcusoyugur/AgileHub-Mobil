import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../models/user.dart';
import '../services/api_exception.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../utils/validators.dart';
import '../widgets/state_views.dart';
import '../widgets/unsaved_changes_guard.dart';

/// Formun açılırken ihtiyaç duyduğu veriler.
class _FormData {
  final List<User> members;

  /// Düzenleme modunda düzenlenen görev; eklemede `null`.
  final Task? task;

  const _FormData(this.members, this.task);
}

/// Görev ekleme ve düzenleme formu.
///
/// [taskId] verilirse (`.../task/:taskId/edit`) görev yüklenip düzenlenir,
/// verilmezse (`.../task/new`) yeni görev eklenir. Panodan açıldıysa rotanın
/// `extra`'sında seçili sprintin id'si gelir.
class TaskFormScreen extends StatefulWidget {
  final String projectId;
  final String? taskId;

  const TaskFormScreen({super.key, required this.projectId, this.taskId});

  bool get isEditing => taskId != null && taskId != 'new';

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _storyPointsController = TextEditingController();

  late Future<_FormData> _future;
  TaskPriority _priority = TaskPriority.medium;
  TaskStatus _status = TaskStatus.todo;
  String? _assignedUserId;

  /// Panodan gelen sprint; eklemede "Bu sprinte ekle" bunu kullanır.
  int? _sprintId;
  bool _addToSprint = true;

  bool _saving = false;
  bool _initialized = false;

  /// Değişiklik olup olmadığını anlamak için formun ilk hâli.
  late _Snapshot _initial;

  @override
  void initState() {
    super.initState();
    _future = _load();
    for (final controller in [
      _titleController,
      _descriptionController,
      _storyPointsController,
    ]) {
      // Değişiklik uyarısı (UnsavedChangesGuard) güncel kalsın diye.
      controller.addListener(_onChanged);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Yönlendirmeden gelen `extra` initState'te okunamaz.
    if (_sprintId == null && !widget.isEditing) {
      final extra = GoRouterState.of(context).extra;
      if (extra is int) _sprintId = extra;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _storyPointsController.dispose();
    super.dispose();
  }

  Future<_FormData> _load() async {
    final projectId = int.tryParse(widget.projectId);
    if (projectId == null) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    final membersFuture = context.read<ProjectService>().getMembers(projectId);

    Task? task;
    if (widget.isEditing) {
      final id = int.tryParse(widget.taskId!);
      if (id == null) {
        throw const ApiException('Görev bulunamadı', statusCode: 404);
      }
      task = await context.read<TaskService>().getTask(id);
    }
    final data = _FormData(await membersFuture, task);
    // Alanlar build sırasında değil burada doldurulur; doldurmak dinleyici
    // üzerinden setState çağırdığı için build içinde hata verir.
    _fill(data);
    return data;
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  /// Yüklenen veriyle alanları bir kez doldurur.
  void _fill(_FormData data) {
    if (_initialized) return;
    _initialized = true;

    final task = data.task;
    if (task != null) {
      _titleController.text = task.title;
      _descriptionController.text = task.description ?? '';
      _storyPointsController.text = task.storyPoints?.toString() ?? '';
      _priority = task.priority;
      _status = task.status;
      _assignedUserId = task.assignedUserId;
    }
    _initial = _snapshot();
  }

  _Snapshot _snapshot() => _Snapshot(
    title: _titleController.text.trim(),
    description: _descriptionController.text.trim(),
    storyPoints: _storyPointsController.text.trim(),
    priority: _priority,
    status: _status,
    assignedUserId: _assignedUserId,
    addToSprint: _addToSprint,
  );

  bool get _hasChanges => _initialized && _snapshot() != _initial;

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _goBack() async {
    if (_hasChanges && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    final p = widget.projectId;
    if (widget.isEditing) {
      context.go('/projects/$p/task/${widget.taskId}');
    } else {
      // Panoya dönerken aynı sprint açılsın.
      context.go('/projects/$p/board', extra: _sprintId);
    }
  }

  Future<void> _save(_FormData data) async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final service = context.read<TaskService>();
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final pointsText = _storyPointsController.text.trim();
    final storyPoints = pointsText.isEmpty ? null : int.parse(pointsText);

    setState(() => _saving = true);
    try {
      final Task saved;
      if (data.task case final task?) {
        saved = await service.updateTask(
          Task(
            id: task.id,
            projectId: task.projectId,
            sprintId: task.sprintId,
            title: title,
            description: description.isEmpty ? null : description,
            status: _status,
            priority: _priority,
            storyPoints: storyPoints,
            assignedUserId: _assignedUserId,
            createdAt: task.createdAt,
          ),
        );
      } else {
        saved = await service.createTask(
          int.parse(widget.projectId),
          title: title,
          description: description.isEmpty ? null : description,
          priority: _priority,
          storyPoints: storyPoints,
          assignedUserId: _assignedUserId,
          sprintId: _addToSprint ? _sprintId : null,
        );
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.isEditing ? 'Görev güncellendi' : 'Görev eklendi',
          ),
        ),
      );
      // Kayıt bitti; çıkarken değişiklik uyarısı çıkmasın.
      _initial = _snapshot();
      context.go('/projects/${widget.projectId}/task/${saved.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnackBar(context, e, fallback: 'Görev kaydedilemedi');
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasChanges,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isEditing ? 'Görevi Düzenle' : 'Görev Ekle'),
          leading: BackButton(onPressed: _goBack),
        ),
        body: FutureBuilder<_FormData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView();
            }
            if (snapshot.hasError) {
              return ErrorView.fromError(
                snapshot.error!,
                fallback: 'Görev yüklenemedi',
                onRetry: _reload,
              );
            }
            return _buildForm(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildForm(_FormData data) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextFormField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Başlık *'),
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            validator: Validators.taskTitle,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descriptionController,
            decoration: const InputDecoration(
              labelText: 'Açıklama',
              alignLabelWithHint: true,
            ),
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 6,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<TaskPriority>(
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Öncelik'),
            items: [
              for (final priority in TaskPriority.values)
                DropdownMenuItem(value: priority, child: Text(priority.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _priority = value);
            },
          ),
          if (widget.isEditing) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<TaskStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Durum'),
              items: [
                for (final status in TaskStatus.values)
                  DropdownMenuItem(value: status, child: Text(status.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _storyPointsController,
            decoration: const InputDecoration(
              labelText: 'Story point',
              hintText: 'Boş bırakılabilir',
            ),
            keyboardType: TextInputType.number,
            validator: Validators.storyPoints,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: _assignedUserId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Atanan kişi'),
            items: _assigneeItems(data),
            onChanged: (value) => setState(() => _assignedUserId = value),
          ),
          if (!widget.isEditing && _sprintId != null) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bu sprinte ekle'),
              subtitle: const Text("Kapalıysa görev backlog'a eklenir"),
              value: _addToSprint,
              onChanged: (value) => setState(() => _addToSprint = value),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : () => _save(data),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<String?>> _assigneeItems(_FormData data) {
    final items = <DropdownMenuItem<String?>>[
      const DropdownMenuItem(value: null, child: Text('Atanmamış')),
      for (final user in data.members)
        DropdownMenuItem(
          value: user.id,
          child: Text(user.fullName, overflow: TextOverflow.ellipsis),
        ),
    ];
    // Atanan kişi artık üye değilse liste hata vermesin, adı yine görünsün.
    final task = data.task;
    final assignedId = task?.assignedUserId;
    if (assignedId != null && !data.members.any((u) => u.id == assignedId)) {
      items.add(
        DropdownMenuItem(
          value: assignedId,
          child: Text(
            task?.assignedUserName ?? 'Eski üye',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    return items;
  }
}

/// Formdaki değerlerin karşılaştırılabilir kopyası.
class _Snapshot {
  final String title;
  final String description;
  final String storyPoints;
  final TaskPriority priority;
  final TaskStatus status;
  final String? assignedUserId;
  final bool addToSprint;

  const _Snapshot({
    required this.title,
    required this.description,
    required this.storyPoints,
    required this.priority,
    required this.status,
    required this.assignedUserId,
    required this.addToSprint,
  });

  @override
  bool operator ==(Object other) =>
      other is _Snapshot &&
      other.title == title &&
      other.description == description &&
      other.storyPoints == storyPoints &&
      other.priority == priority &&
      other.status == status &&
      other.assignedUserId == assignedUserId &&
      other.addToSprint == addToSprint;

  @override
  int get hashCode => Object.hash(
    title,
    description,
    storyPoints,
    priority,
    status,
    assignedUserId,
    addToSprint,
  );
}
