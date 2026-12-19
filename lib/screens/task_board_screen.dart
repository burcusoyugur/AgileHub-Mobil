import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/sprint.dart';
import '../models/task.dart';
import '../services/api_exception.dart';
import '../services/sprint_service.dart';
import '../services/task_service.dart';
import '../widgets/app_back_button.dart';
import '../widgets/sprint_picker.dart';
import '../widgets/state_views.dart';
import '../widgets/task_card.dart';
import '../widgets/task_status_sheet.dart';

class TaskBoardScreen extends StatefulWidget {
  final String projectId;

  const TaskBoardScreen({super.key, required this.projectId});

  @override
  State<TaskBoardScreen> createState() => _TaskBoardScreenState();
}

class _TaskBoardScreenState extends State<TaskBoardScreen> {
  /// Sprintler henüz gelmediyse `null`; app bar'da sabit başlık görünür.
  List<Sprint>? _sprints;

  /// Panoda açık olan sprint. Projede gösterilecek sprint yoksa `null`.
  int? _sprintId;

  List<Task> _tasks = const [];
  bool _loading = true;
  Object? _error;

  /// Son yükleme isteğinin numarası. Sprint hızlıca değiştirilirse geç gelen
  /// eski cevap yenisinin üzerine yazmasın diye kullanılır.
  int _request = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Yönlendirmeden gelen `extra` (sprintId) burada okunabilir, initState'te değil.
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  void didUpdateWidget(TaskBoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // go_router aynı sayfayı başka projeyle yeniden kullanabiliyor.
    if (oldWidget.projectId != widget.projectId) {
      _sprints = null;
      _sprintId = null;
      _tasks = const [];
      _loading = true;
      _error = null;
      _load();
    }
  }

  /// Sprintleri ve seçili sprintin görevlerini getirir. İlk açılışta rota
  /// `extra`'sındaki sprint, o yoksa [defaultSprintId] seçilir; sonraki
  /// yüklemelerde kullanıcının seçtiği sprint korunur.
  Future<void> _load() async {
    final request = ++_request;
    final extra = GoRouterState.of(context).extra;
    final wanted = _sprintId ?? (extra is int ? extra : null);
    final taskService = context.read<TaskService>();
    final sprintService = context.read<SprintService>();

    try {
      final sprints = await _getSprints(sprintService);
      if (!mounted || request != _request) return;
      final sprintId = wanted ?? defaultSprintId(sprints);
      setState(() {
        _sprints = sprints;
        _sprintId = sprintId;
      });

      final tasks = sprintId == null
          ? const <Task>[]
          : await taskService.getSprintTasks(sprintId);
      if (!mounted || request != _request) return;
      setState(() {
        _tasks = tasks;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _tasks = const [];
        _loading = false;
        _error = e;
      });
    }
  }

  Future<List<Sprint>> _getSprints(SprintService service) async {
    final projectId = int.tryParse(widget.projectId);
    if (projectId == null) {
      throw const ApiException('Proje bulunamadı', statusCode: 404);
    }
    return service.getSprints(projectId);
  }

  void _reload() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  void _selectSprint(Sprint sprint) {
    // Eski sprintin görevleri yeni başlığın altında görünmesin.
    _sprintId = sprint.id;
    _tasks = const [];
    _reload();
  }

  void _changeStatus(Task task) {
    changeTaskStatus(
      context,
      task: task,
      service: context.read<TaskService>(),
      onChanged: _replaceTask,
    );
  }

  /// Listedeki görevi aynı id'li yenisiyle değiştirir.
  void _replaceTask(Task updated) {
    if (!mounted) return;
    setState(() {
      _tasks = [for (final t in _tasks) t.id == updated.id ? updated : t];
    });
  }

  @override
  Widget build(BuildContext context) {
    final sprints = _sprints;

    return DefaultTabController(
      length: TaskStatus.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: sprints == null
              ? const Text('Görev Panosu')
              : SprintPicker(
                  sprints: sprints,
                  selectedId: _sprintId,
                  onChanged: _selectSprint,
                ),
          titleSpacing: 0,
          leading: AppBackButton(
            onPressed: () => context.go('/projects/${widget.projectId}'),
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: TaskStatus.values
                .map((s) => Tab(text: _tabLabel(s, _tasks)))
                .toList(),
          ),
        ),
        body: _buildBody(),
        floatingActionButton: FloatingActionButton(
          onPressed: () => context.go(
            '/projects/${widget.projectId}/task/new',
            extra: _sprintId,
          ),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  /// Sekme başlığı: durum adı, görev sayısı ve toplam story point.
  /// Story point girilmemiş görevler toplama 0 olarak katılır.
  String _tabLabel(TaskStatus status, List<Task> tasks) {
    final column = tasks.where((t) => t.status == status);
    final points = column.fold(0, (sum, t) => sum + (t.storyPoints ?? 0));
    return '${status.label} (${column.length} · $points SP)';
  }

  Widget _buildBody() {
    // Yenilerken eski veri ekranda kalır; bekleme göstergesi yalnızca ilk
    // yüklemede, tekrar denemede ve sprint değişiminde çıkar.
    if (_loading) return const LoadingView();

    final error = _error;
    if (error != null) {
      return ErrorView(
        message: errorMessage(error, fallback: 'Görevler yüklenemedi'),
        onRetry: _reload,
      );
    }

    if (_sprintId == null) {
      return const EmptyView(message: 'Bu projede sprint yok');
    }

    return TabBarView(
      children: TaskStatus.values.map((status) {
        final tasks = _tasks.where((t) => t.status == status).toList();
        return RefreshIndicator(
          onRefresh: _load,
          child: _TaskList(
            tasks: tasks,
            projectId: widget.projectId,
            onStatusTap: _changeStatus,
          ),
        );
      }).toList(),
    );
  }
}

class _TaskList extends StatelessWidget {
  final List<Task> tasks;
  final String projectId;
  final ValueChanged<Task> onStatusTap;

  const _TaskList({
    required this.tasks,
    required this.projectId,
    required this.onStatusTap,
  });

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      // Aşağı çekip yenileme boş sekmede de çalışsın diye kaydırılabilir.
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: const EmptyView(message: 'Bu sütunda görev yok'),
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      // Alttaki boşluk, son kartın "+" düğmesinin altında kalmaması için.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return TaskCard(
          task: task,
          onTap: () => context.go('/projects/$projectId/task/${task.id}'),
          onStatusTap: () => onStatusTap(task),
        );
      },
    );
  }
}
