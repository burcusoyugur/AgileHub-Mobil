import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/sprint.dart';
import '../models/task.dart';
import '../services/api_exception.dart';
import '../services/sprint_service.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_back_button.dart';
import '../widgets/comment_section.dart';
import '../widgets/sprint_status_chip.dart';
import '../widgets/state_views.dart';
import '../widgets/task_card.dart';
import '../widgets/task_status_sheet.dart';

/// Detay ekranında gösterilecek veriler: görev ve (varsa) sprinti.
class _TaskDetailData {
  final Task task;

  /// Görev backlog'daysa ya da sprint okunamadıysa `null`.
  final Sprint? sprint;

  const _TaskDetailData(this.task, this.sprint);
}

/// Görevle ilgili her şeyin görüldüğü ekran: bilgiler, durum değiştirme,
/// düzenlemeye geçiş, silme ve yorumlar (`CommentSection`).
class TaskDetailScreen extends StatefulWidget {
  final String projectId;
  final String taskId;

  const TaskDetailScreen({
    super.key,
    required this.projectId,
    required this.taskId,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  late Future<_TaskDetailData> _future;

  /// Durum değiştirilince ekrandaki görev; yeniden yüklemede sıfırlanır.
  Task? _changedTask;

  /// Yorumlar bölümü kendi verisini yükler; aşağı çekip yenileyince o da
  /// yeniden yüklensin diye anahtarı bu sayıyla değişir.
  int _reloadCount = 0;

  /// Silme sürerken düğme tekrar basılamasın.
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(TaskDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // go_router aynı sayfayı başka görevle yeniden kullanabiliyor.
    if (oldWidget.taskId != widget.taskId) {
      _changedTask = null;
      _future = _load();
    }
  }

  Future<_TaskDetailData> _load() async {
    final id = int.tryParse(widget.taskId);
    if (id == null) {
      throw const ApiException('Görev bulunamadı', statusCode: 404);
    }

    final task = await context.read<TaskService>().getTask(id);
    return _TaskDetailData(task, await _loadSprint(task.sprintId));
  }

  /// Sprint adı yalnızca bilgi içindir; okunamazsa görev yine gösterilir.
  Future<Sprint?> _loadSprint(int? sprintId) async {
    if (sprintId == null) return null;
    try {
      return await context.read<SprintService>().getSprint(sprintId);
    } on ApiException {
      return null;
    }
  }

  void _reload() {
    setState(() {
      _changedTask = null;
      _reloadCount++;
      _future = _load();
    });
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _changedTask = null;
      _reloadCount++;
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // Hata FutureBuilder üzerinden ekranda gösteriliyor.
    }
  }

  void _onTaskChanged(Task task) {
    if (!mounted) return;
    setState(() => _changedTask = task);
  }

  /// Geri dönünce pano görevin sprintini açsın (backlog'daysa varsayılan sprint).
  void _goBack(Task? task) {
    context.go('/projects/${widget.projectId}/board', extra: task?.sprintId);
  }

  /// Onay alınca görevi siler ve panoya döner; hata olursa ekranda kalır.
  Future<void> _deleteTask(Task task) async {
    final service = context.read<TaskService>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Görevi sil'),
        content: Text(
          '"${task.title}" görevi ve yorumları silinsin mi? '
          'Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Ekran panoya geçince bu context kalkar; bildirim ve yönlendirme önceden alınır.
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _deleting = true);
    try {
      await service.deleteTask(task.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Görev silindi')));
      router.go('/projects/${widget.projectId}/board', extra: task.sprintId);
    } catch (e) {
      if (mounted) setState(() => _deleting = false);
      showErrorSnackBarOn(messenger, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TaskDetailData>(
      future: _future,
      builder: (context, snapshot) {
        final task = _changedTask ?? snapshot.data?.task;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Görev Detayı'),
            leading: AppBackButton(onPressed: () => _goBack(task)),
            actions: [
              if (task != null)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Düzenle',
                  onPressed: () => context.go(
                    '/projects/${widget.projectId}/task/${task.id}/edit',
                  ),
                ),
              if (task != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Görevi sil',
                  onPressed: _deleting ? null : () => _deleteTask(task),
                ),
            ],
          ),
          body: _buildBody(snapshot, task),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<_TaskDetailData> snapshot, Task? task) {
    // Yenilerken eski veri ekranda kalsın, sadece ilk yüklemede bekleme göster.
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const LoadingView();
    }
    if (snapshot.hasError) {
      return ErrorView.fromError(
        snapshot.error!,
        fallback: 'Görev yüklenemedi',
        onRetry: _reload,
      );
    }

    final shownTask = task!;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        // Ekran dolmasa da aşağı çekerek yenilenebilsin.
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _TaskHeader(
            task: shownTask,
            onStatusTap: () => changeTaskStatus(
              context,
              task: shownTask,
              service: context.read<TaskService>(),
              onChanged: _onTaskChanged,
            ),
          ),
          const SizedBox(height: 12),
          _DescriptionCard(description: shownTask.description),
          const SizedBox(height: 12),
          _InfoCard(task: shownTask, sprint: snapshot.data!.sprint),
          const SizedBox(height: 24),
          CommentSection(
            key: ValueKey('yorumlar-${shownTask.id}-$_reloadCount'),
            taskId: shownTask.id,
          ),
        ],
      ),
    );
  }
}

/// Başlık, durum/öncelik/SP çipleri ve "Durumu değiştir" düğmesi.
class _TaskHeader extends StatelessWidget {
  final Task task;
  final VoidCallback onStatusTap;

  const _TaskHeader({required this.task, required this.onStatusTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  key: const ValueKey('task-detail-status'),
                  text: task.status.label,
                  color: _statusColor(task.status),
                  semanticLabel: 'Durum: ${task.status.label}',
                ),
                _Pill(
                  text: task.priority.label,
                  color: TaskCard.priorityColor(colors, task.priority),
                  semanticLabel: 'Öncelik: ${task.priority.label}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: onStatusTap,
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Durumu değiştir'),
            ),
          ],
        ),
      ),
    );
  }

  static Color _statusColor(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return AppTheme.todoColor;
      case TaskStatus.inProgress:
        return AppTheme.inProgressColor;
      case TaskStatus.testing:
        return AppTheme.testingColor;
      case TaskStatus.done:
        return AppTheme.doneColor;
    }
  }
}

class _DescriptionCard extends StatelessWidget {
  final String? description;

  const _DescriptionCard({required this.description});

  @override
  Widget build(BuildContext context) {
    final text = description?.trim() ?? '';
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CardTitle('Açıklama'),
            const SizedBox(height: 8),
            if (text.isEmpty)
              Text(
                'Açıklama eklenmemiş.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              // Satır sonları Text'te zaten korunur.
              SelectableText(text, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Sprint, atanan kişi, story point ve oluşturulma tarihi.
class _InfoCard extends StatelessWidget {
  final Task task;
  final Sprint? sprint;

  const _InfoCard({required this.task, required this.sprint});

  @override
  Widget build(BuildContext context) {
    final Widget sprintValue;
    if (task.sprintId == null) {
      sprintValue = const Text('Backlog');
    } else if (sprint case final s?) {
      sprintValue = Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(s.name),
          SprintStatusChip(status: s.status),
        ],
      );
    } else {
      sprintValue = Text('Sprint #${task.sprintId}');
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CardTitle('Bilgiler'),
            const SizedBox(height: 8),
            _InfoRow(label: 'Sprint', child: sprintValue),
            _InfoRow(
              label: 'Atanan kişi',
              child: Text(task.assignedUserName ?? 'Atanmamış'),
            ),
            _InfoRow(
              label: 'Story point',
              child: Text(task.storyPoints?.toString() ?? '–'),
            ),
            _InfoRow(
              label: 'Oluşturulma',
              child: Text(formatDate(task.createdAt)),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final Widget child;

  const _InfoRow({required this.label, required this.child});

  /// Bu yazı ölçeğinin üstünde etiket değerin üstüne geçer. Android'in yazı
  /// boyutu adımları 1.0, 1.15, 1.3, 1.5, 1.8, 2.0; 1.15'te etiketler sığıyor.
  static const _stackAbove = 1.2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelText = Text(
      label,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final value = DefaultTextStyle.merge(
      style: theme.textTheme.bodyMedium,
      child: child,
    );

    // Telefonun yazı boyutu büyütülünce etiket 110 dp'lik sütuna sığmıyor ve
    // kelime ortasından bölünüyordu ("Oluşturul-ma"). O zaman etiket üstte,
    // değer altta durur.
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (textScale > _stackAbove) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [labelText, const SizedBox(height: 2), value],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: labelText),
          Expanded(child: value),
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  final String text;

  const _CardTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

/// Renkli küçük etiket: yazı ve kenar rengi verilen renk, zemin onun soluğu.
class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final String semanticLabel;

  const _Pill({
    super.key,
    required this.text,
    required this.color,
    required this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
