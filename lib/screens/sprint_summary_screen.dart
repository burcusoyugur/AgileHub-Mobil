import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/burndown.dart';
import '../models/sprint.dart';
import '../models/sprint_summary.dart';
import '../models/task.dart';
import '../services/sprint_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_back_button.dart';
import '../widgets/burndown_chart.dart';
import '../widgets/sprint_picker.dart';
import '../widgets/state_views.dart';

/// Hangi sprintin özetinin açılacağını belirler: [requestedId] projenin
/// sprintlerinden biriyse o; yoksa aktif sprint; o da yoksa en son biten
/// tamamlanmış sprint. Gösterilecek sprint yoksa `null`.
///
/// İptal edilen sprintler seçilmez (özetleri anlamlı değil).
@visibleForTesting
int? summarySprintId(List<Sprint> sprints, {int? requestedId}) {
  if (requestedId != null && sprints.any((s) => s.id == requestedId)) {
    return requestedId;
  }
  for (final sprint in sprints) {
    if (sprint.isActive) return sprint.id;
  }
  Sprint? lastCompleted;
  for (final sprint in sprints) {
    if (sprint.status != SprintStatus.completed) continue;
    if (lastCompleted == null ||
        sprint.endDate.isAfter(lastCompleted.endDate)) {
      lastCompleted = sprint;
    }
  }
  return lastCompleted?.id;
}

/// Seçilen sprintin ilerlemesi: özet kartları, duruma ve kişiye göre dağılım
/// ve burndown grafiği.
///
/// Özet ile burndown paralel yüklenir; grafik hatası ekranın geri kalanını
/// bozmaz, yalnızca grafik kartında gösterilir.
class SprintSummaryScreen extends StatefulWidget {
  final String projectId;

  /// Adresteki `?sprintId=`; yoksa aktif (o da yoksa son tamamlanan) sprint.
  final int? sprintId;

  const SprintSummaryScreen({
    super.key,
    required this.projectId,
    this.sprintId,
  });

  @override
  State<SprintSummaryScreen> createState() => _SprintSummaryScreenState();
}

class _SprintSummaryScreenState extends State<SprintSummaryScreen> {
  /// İptal edilmemiş sprintler; seçici bunları gösterir.
  List<Sprint>? _sprints;
  int? _sprintId;

  SprintSummary? _summary;
  Object? _summaryError;

  Burndown? _burndown;
  Object? _burndownError;
  bool _burndownLoading = false;

  /// İlk yüklemede (hiç veri yokken) tam ekran bekleme gösterilir.
  bool _loading = true;

  /// Son isteğin numarası; sprint hızlı değişirse geç gelen eski cevap yenisinin
  /// üzerine yazmasın diye kullanılır.
  int _request = 0;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // ScaffoldMessenger initState'te okunamadığı için yükleme burada başlar.
    if (!_started) {
      _started = true;
      _load();
    }
  }

  /// Sprintleri ve seçili sprintin özetiyle grafiğini yükler.
  /// [keepData] doluyken (aşağı çekip yenileme) eski içerik ekranda kalır.
  Future<void> _load({bool keepData = false}) async {
    final request = ++_request;
    final service = context.read<SprintService>();
    final messenger = ScaffoldMessenger.of(context);
    final hadData = keepData && _summary != null;
    setState(() {
      _loading = !hadData;
      _summaryError = null;
      if (!hadData) _summary = null;
    });

    final List<Sprint> sprints;
    try {
      final all = await service.getSprints(int.parse(widget.projectId));
      sprints = all.where((s) => s.status != SprintStatus.cancelled).toList();
    } catch (error) {
      if (!mounted || request != _request) return;
      if (hadData) {
        showErrorSnackBarOn(messenger, error);
        setState(() => _loading = false);
      } else {
        setState(() {
          _loading = false;
          _summaryError = error;
        });
      }
      return;
    }
    if (!mounted || request != _request) return;

    final id = summarySprintId(
      sprints,
      requestedId: _sprintId ?? widget.sprintId,
    );
    setState(() {
      _sprints = sprints;
      _sprintId = id;
    });
    if (id == null) {
      setState(() => _loading = false);
      return;
    }
    await _loadSprint(id, request, keepData: hadData);
  }

  /// Özeti ve burndown'u paralel getirir; ikisi birbirinin hatasından etkilenmez.
  Future<void> _loadSprint(int id, int request, {bool keepData = false}) async {
    final service = context.read<SprintService>();
    final messenger = ScaffoldMessenger.of(context);

    final burndown = service.getBurndown(id);
    // Özet beklenirken grafik hatası "işlenmemiş hata" sayılmasın.
    burndown.ignore();
    setState(() => _burndownLoading = true);
    _finishBurndown(burndown, request);

    try {
      final summary = await service.getSummary(id);
      if (!mounted || request != _request) return;
      setState(() {
        _summary = summary;
        _summaryError = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      if (keepData) {
        showErrorSnackBarOn(messenger, error);
        setState(() => _loading = false);
      } else {
        setState(() {
          _summaryError = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _finishBurndown(Future<Burndown> future, int request) async {
    try {
      final data = await future;
      if (!mounted || request != _request) return;
      setState(() {
        _burndown = data;
        _burndownError = null;
        _burndownLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _burndownError = error;
        _burndownLoading = false;
      });
    }
  }

  void _retryBurndown() {
    final id = _sprintId;
    if (id == null) return;
    setState(() {
      _burndownLoading = true;
      _burndownError = null;
    });
    _finishBurndown(context.read<SprintService>().getBurndown(id), _request);
  }

  void _selectSprint(Sprint sprint) {
    _sprintId = sprint.id;
    _burndown = null;
    _burndownError = null;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final sprints = _sprints;

    return Scaffold(
      appBar: AppBar(
        title: sprints == null || sprints.isEmpty
            ? const Text('Sprint Özeti')
            : SprintPicker(
                sprints: sprints,
                selectedId: _sprintId,
                onChanged: _selectSprint,
              ),
        titleSpacing: 0,
        leading: AppBackButton(
          onPressed: () => context.go('/projects/${widget.projectId}'),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView();

    final summary = _summary;
    if (summary == null) {
      final error = _summaryError;
      if (error != null) {
        return ErrorView.fromError(error, onRetry: _load);
      }
      return const EmptyView(
        icon: Icons.insights_outlined,
        message: 'Özeti gösterilecek sprint yok.',
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(keepData: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _SummaryCards(summary: summary),
          const SizedBox(height: 24),
          _Section(
            title: 'Duruma göre',
            child: _StatusBreakdownView(items: summary.statusBreakdown),
          ),
          const SizedBox(height: 24),
          _Section(title: 'Burndown', child: _buildBurndown()),
          const SizedBox(height: 24),
          _Section(
            title: 'Ekip',
            child: _MemberBreakdownView(items: summary.memberBreakdown),
          ),
        ],
      ),
    );
  }

  Widget _buildBurndown() {
    final data = _burndown;
    final error = _burndownError;
    if (data == null) {
      if (_burndownLoading || error == null) {
        return const SizedBox(
          height: BurndownChart.chartHeight,
          child: LoadingView(),
        );
      }
      // Tam ekran ErrorView grafik alanına sığmaz; küçük bir hata kartı.
      return Row(
        children: [
          Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
          const SizedBox(width: 12),
          Expanded(child: Text(errorMessage(error))),
          TextButton(
            onPressed: _retryBurndown,
            child: const Text('Tekrar dene'),
          ),
        ],
      );
    }
    return BurndownChart(data: data);
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

/// 2×2 özet kartları ve altında ilerleme çubuğu.
class _SummaryCards extends StatelessWidget {
  final SprintSummary summary;

  const _SummaryCards({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${formatDateRange(summary.startDate, summary.endDate)} · '
          '${summary.totalDays} gün',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'İlerleme',
                value: '%${summary.progressPercent}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Story point',
                value: formatStoryPoints(
                  summary.completedStoryPoints,
                  summary.totalStoryPoints,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Biten görev',
                value: '${summary.completedTasks} / ${summary.totalTasks}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Kalan gün',
                value: '${summary.remainingDays} gün',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: summary.progressPercent.clamp(0, 100) / 100,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;

  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(TaskStatus status) {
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

/// Durum renkleriyle yatay yığın çubuk ve altında satırlar.
class _StatusBreakdownView extends StatelessWidget {
  final List<StatusBreakdown> items;

  const _StatusBreakdownView({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Çubuk story point'e göre; hiç story point yoksa görev sayısına göre.
    final totalSp = items.fold<int>(0, (sum, i) => sum + i.storyPoints);
    int weight(StatusBreakdown i) => totalSp > 0 ? i.storyPoints : i.taskCount;
    final segments = items.where((i) => weight(i) > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: segments.isEmpty
                ? ColoredBox(color: colors.surfaceContainerHighest)
                : Row(
                    children: [
                      for (final item in segments)
                        Expanded(
                          flex: weight(item),
                          child: ColoredBox(color: _statusColor(item.status)),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _statusColor(item.status),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(item.status.label)),
                Flexible(
                  // Büyük yazıda "…" ile kesilip SP kayboluyordu; sığmazsa
                  // alt satıra iner. Sayı ile birim arasındaki bölünmez
                  // boşluk ( ) satırın "·"dan sonra kırılmasını sağlar.
                  child: Text(
                    '${item.taskCount} görev · ${item.storyPoints} SP',
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Kişi başına satır: baş harf dairesi, ad, "5/8 SP" ve küçük ilerleme çubuğu.
class _MemberBreakdownView extends StatelessWidget {
  final List<MemberBreakdown> items;

  const _MemberBreakdownView({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(
        'Bu sprintte görev yok.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Column(children: [for (final item in items) _MemberRow(item: item)]);
  }
}

class _MemberRow extends StatelessWidget {
  final MemberBreakdown item;

  const _MemberRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unassigned = item.userId == null;
    final progress = item.storyPoints > 0
        ? (item.completedStoryPoints / item.storyPoints).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colors.secondaryContainer,
            foregroundColor: colors.onSecondaryContainer,
            child: unassigned
                ? const Icon(Icons.person_outline, size: 20)
                : Text(item.name.isEmpty ? '?' : item.name[0].toUpperCase()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${item.completedStoryPoints}/${item.storyPoints} SP',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
