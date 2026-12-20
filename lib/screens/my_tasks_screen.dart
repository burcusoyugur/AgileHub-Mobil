import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/project.dart';
import '../models/task.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../widgets/app_back_button.dart';
import '../widgets/state_views.dart';
import '../widgets/task_card.dart';
import '../widgets/task_status_sheet.dart';

/// Üstteki durum çipleri.
enum _StatusFilter {
  open('Açık'),
  inProgress('Yapılıyor'),
  testing('Test'),
  todo('Yapılacak'),
  done('Bitti'),
  all('Tümü');

  final String label;

  const _StatusFilter(this.label);

  TaskStatus? get status => switch (this) {
    _StatusFilter.inProgress => TaskStatus.inProgress,
    _StatusFilter.testing => TaskStatus.testing,
    _StatusFilter.todo => TaskStatus.todo,
    _StatusFilter.done => TaskStatus.done,
    _StatusFilter.open || _StatusFilter.all => null,
  };

  /// Görev bu filtrede görünür mü (durum değişince listeden düşmesi için).
  bool shows(Task task) => switch (this) {
    _StatusFilter.open => task.status != TaskStatus.done,
    _StatusFilter.all => true,
    _ => task.status == status,
  };
}

/// Giriş yapan kullanıcıya atanmış görevler; projeye göre gruplu.
class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  _StatusFilter _statusFilter = _StatusFilter.open;
  int? _projectId;

  /// Proje adları ve açılır liste için; bir kez yüklenir.
  List<Project>? _projects;
  List<Task>? _tasks;
  Object? _error;
  bool _loading = false;

  /// Filtre hızlı değişirse eski isteğin cevabı yenisinin üstüne yazmasın.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _isDefaultFilter =>
      _statusFilter == _StatusFilter.open && _projectId == null;

  Future<void> _load() async {
    final requestId = ++_requestId;
    final taskService = context.read<TaskService>();
    final projectService = context.read<ProjectService>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait<Object>([
        if (_projects == null) projectService.getProjects(),
        taskService.getMyTasks(
          status: _statusFilter.status,
          projectId: _projectId,
          openOnly: _statusFilter == _StatusFilter.open,
        ),
      ]);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        if (results.length == 2) _projects = results.first as List<Project>;
        _tasks = results.last as List<Task>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      // Liste ekrandaysa onu bozmadan yalnızca bildirim göster.
      if (_tasks != null) showErrorSnackBar(context, e);
    }
  }

  void _setStatusFilter(_StatusFilter filter) {
    if (filter == _statusFilter) return;
    setState(() => _statusFilter = filter);
    _load();
  }

  void _setProject(int? projectId) {
    if (projectId == _projectId) return;
    setState(() => _projectId = projectId);
    _load();
  }

  void _changeStatus(Task task) {
    changeTaskStatus(
      context,
      task: task,
      service: context.read<TaskService>(),
      onChanged: _replaceTask,
    );
  }

  void _replaceTask(Task updated) {
    final tasks = _tasks;
    if (!mounted || tasks == null) return;
    setState(() {
      _tasks = [for (final t in tasks) t.id == updated.id ? updated : t];
    });
  }

  /// Durumu değişip filtreye artık uymayan görev listeden düşer; değişiklik
  /// geri alınırsa (hata) yeniden görünür.
  List<Task> get _visibleTasks =>
      (_tasks ?? const <Task>[]).where(_statusFilter.shows).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Görevlerim'),
        leading: AppBackButton(onPressed: () => context.go('/projects')),
      ),
      body: Column(
        children: [
          _StatusChips(selected: _statusFilter, onSelected: _setStatusFilter),
          if (_projects case final projects?)
            _ProjectDropdown(
              projects: projects,
              selectedId: _projectId,
              onChanged: _setProject,
            ),
          SizedBox(
            height: 2,
            child: _loading && _tasks != null
                ? const LinearProgressIndicator()
                : null,
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_tasks == null) {
      final error = _error;
      if (error != null && !_loading) {
        return ErrorView.fromError(
          error,
          fallback: 'Görevler yüklenemedi',
          onRetry: _load,
        );
      }
      return const LoadingView();
    }

    final groups = _groupByProject(_visibleTasks);
    return RefreshIndicator(
      onRefresh: _load,
      child: groups.isEmpty
          ? _ScrollableEmpty(
              message: _isDefaultFilter
                  ? 'Sana atanmış açık görev yok.'
                  : 'Bu filtreyle eşleşen görev yok.',
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                for (final group in groups) ...[
                  _GroupHeader(group: group),
                  for (final task in group.tasks) ...[
                    TaskCard(
                      task: task,
                      onTap: () => context.go(
                        '/projects/${task.projectId}/task/${task.id}',
                      ),
                      onStatusTap: () => _changeStatus(task),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                ],
              ],
            ),
    );
  }

  /// Görevleri projeye göre gruplar. Gruplar proje adına göre, gruptaki
  /// görevler sunucunun sırasıyla (Yapılıyor, Test, Yapılacak, Bitti) gelir.
  List<_ProjectGroup> _groupByProject(List<Task> tasks) {
    final names = {
      for (final p in _projects ?? const <Project>[]) p.id: p.name,
    };
    final byProject = <int, List<Task>>{};
    for (final task in tasks) {
      byProject.putIfAbsent(task.projectId, () => []).add(task);
    }
    return [
      for (final entry in byProject.entries)
        _ProjectGroup(names[entry.key] ?? 'Proje #${entry.key}', entry.value),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}

class _ProjectGroup {
  final String name;
  final List<Task> tasks;

  const _ProjectGroup(this.name, this.tasks);

  int get storyPoints => tasks.fold(0, (sum, t) => sum + (t.storyPoints ?? 0));
}

class _StatusChips extends StatelessWidget {
  final _StatusFilter selected;
  final ValueChanged<_StatusFilter> onSelected;

  const _StatusChips({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final filter in _StatusFilter.values) ...[
            ChoiceChip(
              label: Text(filter.label),
              selected: filter == selected,
              onSelected: (_) => onSelected(filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _ProjectDropdown extends StatelessWidget {
  final List<Project> projects;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  const _ProjectDropdown({
    required this.projects,
    required this.selectedId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: DropdownButtonFormField<int?>(
        initialValue: selectedId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Proje', isDense: true),
        items: [
          const DropdownMenuItem(value: null, child: Text('Bütün projeler')),
          for (final project in projects)
            DropdownMenuItem(
              value: project.id,
              child: Text(project.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final _ProjectGroup group;

  const _GroupHeader({required this.group});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Text(
                group.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            // Büyük yazıda sayılar satırın yarısını geçmez, gerekirse iki
            // satıra iner; proje adına da yer kalır.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                '${group.tasks.length} görev · ${group.storyPoints} SP',
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boş liste; aşağı çekip yenileme çalışsın diye kaydırılabilir.
class _ScrollableEmpty extends StatelessWidget {
  final String message;

  const _ScrollableEmpty({required this.message});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: EmptyView(
            icon: Icons.assignment_turned_in_outlined,
            message: message,
          ),
        ),
      ),
    );
  }
}
