import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../models/task_filter.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../services/api_exception.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../widgets/app_back_button.dart';
import '../widgets/state_views.dart';
import '../widgets/task_card.dart';
import '../widgets/task_status_sheet.dart';

/// Projenin bütün görevleri: arama ve durum / öncelik / atanan kişi / backlog
/// filtreleri. Süzme sunucuda yapılır ([TaskService.getProjectTasks]).
class ProjectTasksScreen extends StatefulWidget {
  final String projectId;

  const ProjectTasksScreen({super.key, required this.projectId});

  /// Yazmayı bırakınca aramanın başlaması için beklenen süre.
  static const searchDelay = Duration(milliseconds: 400);

  @override
  State<ProjectTasksScreen> createState() => _ProjectTasksScreenState();
}

class _ProjectTasksScreenState extends State<ProjectTasksScreen> {
  final _search = TextEditingController();
  Timer? _searchTimer;

  TaskFilter _filter = TaskFilter.none;

  /// Henüz hiç yüklenmediyse `null`.
  List<Task>? _tasks;
  bool _loading = true;
  Object? _error;

  /// "Atanan" filtresindeki kişiler. Yüklenemezse yalnızca "Bana atananlar"
  /// seçilebilir.
  List<User> _members = const [];

  /// Son yükleme isteğinin numarası; filtre hızlıca değişirse geç gelen eski
  /// cevap yenisinin üzerine yazmasın diye.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadMembers();
  }

  @override
  void didUpdateWidget(ProjectTasksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // go_router aynı sayfayı başka projeyle yeniden kullanabiliyor.
    if (oldWidget.projectId != widget.projectId) {
      _searchTimer?.cancel();
      _search.clear();
      _filter = TaskFilter.none;
      _tasks = null;
      _members = const [];
      _reload();
      _loadMembers();
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  int? get _projectId => int.tryParse(widget.projectId);

  Future<void> _load() async {
    final request = ++_request;
    final filter = _filter;
    try {
      final id = _projectId;
      if (id == null) {
        throw const ApiException('Proje bulunamadı', statusCode: 404);
      }
      final tasks = await context.read<TaskService>().getProjectTasks(
        id,
        filter: filter,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _tasks = tasks;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      final hasData = _tasks != null;
      setState(() {
        _loading = false;
        // Liste ekrandayken (yenileme, filtre değişimi) hata kısa bildirimle
        // gösterilir; liste ancak ilk yüklemede hataya döner.
        if (!hasData) _error = e;
      });
      if (hasData) {
        showErrorSnackBar(context, e, fallback: 'Görevler yüklenemedi');
      }
    }
  }

  Future<void> _loadMembers() async {
    final id = _projectId;
    if (id == null) return;
    try {
      final members = await context.read<ProjectService>().getMembers(id);
      if (mounted) setState(() => _members = members);
    } catch (_) {
      // Kişi listesi olmadan da "Bana atananlar" seçilebilir.
    }
  }

  void _reload() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  void _setFilter(TaskFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    _reload();
  }

  void _onSearchChanged(String text) {
    setState(() {}); // Temizle düğmesi görünsün / kaybolsun.
    _searchTimer?.cancel();
    _searchTimer = Timer(ProjectTasksScreen.searchDelay, () {
      _setFilter(
        text.trim().isEmpty
            ? _filter.copyWith(clearQuery: true)
            : _filter.copyWith(query: text),
      );
    });
  }

  void _clearSearch() {
    _searchTimer?.cancel();
    _search.clear();
    setState(() {});
    _setFilter(_filter.copyWith(clearQuery: true));
  }

  void _clearFilters() {
    _searchTimer?.cancel();
    _search.clear();
    _setFilter(TaskFilter.none);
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

  /// Durum filtresi seçiliyken durumu değiştirilen görev listeden düşer;
  /// değişiklik geri alınırsa (hata) yeniden görünür.
  List<Task> get _visibleTasks {
    final status = _filter.status;
    final tasks = _tasks ?? const <Task>[];
    return status == null
        ? tasks
        : tasks.where((t) => t.status == status).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Görevler'),
        leading: AppBackButton(
          onPressed: () => context.go('/projects/${widget.projectId}'),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Başlık veya açıklamada ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Aramayı temizle',
                        onPressed: _clearSearch,
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          _FilterBar(
            filter: _filter,
            members: _members,
            currentUserId: context.select<AuthProvider, String?>(
              (auth) => auth.currentUser?.id,
            ),
            onChanged: _setFilter,
            onClear: _clearFilters,
          ),
          SizedBox(
            height: 4,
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
    final tasks = _tasks;
    if (tasks == null) {
      final error = _error;
      if (error != null && !_loading) {
        return ErrorView.fromError(
          error,
          fallback: 'Görevler yüklenemedi',
          onRetry: _reload,
        );
      }
      return const LoadingView();
    }

    final visible = _visibleTasks;
    final points = visible.fold(0, (sum, t) => sum + (t.storyPoints ?? 0));

    return RefreshIndicator(
      onRefresh: _load,
      child: visible.isEmpty
          ? _ScrollableEmpty(filtered: !_filter.isEmpty, onClear: _clearFilters)
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: visible.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Text(
                    '${visible.length} görev · $points SP',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  );
                }
                final task = visible[index - 1];
                return TaskCard(
                  task: task,
                  onTap: () => context.go(
                    '/projects/${widget.projectId}/task/${task.id}',
                  ),
                  onStatusTap: () => _changeStatus(task),
                );
              },
            ),
    );
  }
}

/// Boş liste; aşağı çekip yenileme çalışsın diye kaydırılabilir.
class _ScrollableEmpty extends StatelessWidget {
  final bool filtered;
  final VoidCallback onClear;

  const _ScrollableEmpty({required this.filtered, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EmptyView(
                  icon: filtered
                      ? Icons.filter_alt_off_outlined
                      : Icons.inbox_outlined,
                  message: filtered
                      ? 'Filtrelerle eşleşen görev yok.'
                      : 'Bu projede henüz görev yok.',
                ),
                if (filtered)
                  TextButton(
                    onPressed: onClear,
                    child: const Text('Filtreleri temizle'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Seçimi alttan açılan pencerede yapılan filtre değeri. `value == null`
/// "filtre yok" (Tümü) demektir; pencere kapatılırsa seçim hiç dönmez.
class _Choice<T> {
  final T? value;

  const _Choice(this.value);
}

/// Yatay kaydırılan filtre çipleri.
class _FilterBar extends StatelessWidget {
  final TaskFilter filter;
  final List<User> members;
  final String? currentUserId;
  final ValueChanged<TaskFilter> onChanged;
  final VoidCallback onClear;

  const _FilterBar({
    required this.filter,
    required this.members,
    required this.currentUserId,
    required this.onChanged,
    required this.onClear,
  });

  String? get _assigneeLabel {
    final id = filter.assignedUserId;
    if (id == null) return null;
    if (id == currentUserId) return 'Bana atananlar';
    for (final m in members) {
      if (m.id == id) return m.fullName;
    }
    return 'Seçili kişi';
  }

  Future<void> _pickStatus(BuildContext context) async {
    final choice = await _showOptions<TaskStatus>(
      context,
      title: 'Durum',
      selected: filter.status,
      options: {for (final s in TaskStatus.values) s: s.label},
    );
    if (choice == null) return;
    onChanged(
      choice.value == null
          ? filter.copyWith(clearStatus: true)
          : filter.copyWith(status: choice.value),
    );
  }

  Future<void> _pickPriority(BuildContext context) async {
    final choice = await _showOptions<TaskPriority>(
      context,
      title: 'Öncelik',
      selected: filter.priority,
      // Yüksekten düşüğe.
      options: {for (final p in TaskPriority.values.reversed) p: p.label},
    );
    if (choice == null) return;
    onChanged(
      choice.value == null
          ? filter.copyWith(clearPriority: true)
          : filter.copyWith(priority: choice.value),
    );
  }

  Future<void> _pickAssignee(BuildContext context) async {
    final me = currentUserId;
    final choice = await _showOptions<String>(
      context,
      title: 'Atanan',
      selected: filter.assignedUserId,
      options: {
        ?me: 'Bana atananlar',
        for (final m in members)
          if (m.id != me) m.id: m.fullName,
      },
    );
    if (choice == null) return;
    onChanged(
      choice.value == null
          ? filter.copyWith(clearAssignedUser: true)
          : filter.copyWith(assignedUserId: choice.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          _MenuChip(
            label: 'Durum',
            value: filter.status?.label,
            onTap: () => _pickStatus(context),
          ),
          const SizedBox(width: 8),
          _MenuChip(
            label: 'Öncelik',
            value: filter.priority?.label,
            onTap: () => _pickPriority(context),
          ),
          const SizedBox(width: 8),
          _MenuChip(
            label: 'Atanan',
            value: _assigneeLabel,
            onTap: () => _pickAssignee(context),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Yalnızca backlog'),
            selected: filter.backlogOnly,
            onSelected: (v) => onChanged(filter.copyWith(backlogOnly: v)),
          ),
          if (!filter.isEmpty) ...[
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.close, size: 18),
              label: const Text('Temizle'),
              onPressed: onClear,
            ),
          ],
        ],
      ),
    );
  }
}

/// Dokununca seçenek penceresi açan çip; değer seçiliyse vurgulanır ve
/// etiketinde değeri gösterir ("Durum: Test").
class _MenuChip extends StatelessWidget {
  final String label;
  final String? value;
  final VoidCallback onTap;

  const _MenuChip({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value == null ? label : '$label: $value'),
          const Icon(Icons.arrow_drop_down, size: 18),
        ],
      ),
      selected: value != null,
      showCheckmark: false,
      onSelected: (_) => onTap(),
    );
  }
}

/// "Tümü" ve [options]'ı listeleyen alttan açılan pencere.
Future<_Choice<T>?> _showOptions<T>(
  BuildContext context, {
  required String title,
  required T? selected,
  required Map<T, String> options,
}) {
  return showModalBottomSheet<_Choice<T>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final colors = Theme.of(context).colorScheme;
      Widget tile(T? value, String text) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: Text(text),
        selected: value == selected,
        trailing: value == selected
            ? Icon(Icons.check, color: colors.primary)
            : null,
        onTap: () => Navigator.of(context).pop(_Choice<T>(value)),
      );

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              tile(null, 'Tümü'),
              for (final e in options.entries) tile(e.key, e.value),
            ],
          ),
        ),
      );
    },
  );
}
