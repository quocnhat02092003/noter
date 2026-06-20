import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/design.dart';
import '../../core/enums.dart';
import '../../data/local/database.dart';
import 'task_providers.dart';

/// Insights over completed work: totals, current streak, the last 7 days, and a
/// per-context breakdown. All derived from [allTasksProvider] — no extra schema.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(allTasksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê')),
      body: tasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (tasks) => _StatsBody(tasks: tasks),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.tasks});
  final List<TaskRow> tasks;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = tasks.where((t) => t.status.isDone).toList();
    final open = tasks.length - done.length;
    final rate = tasks.isEmpty ? 0.0 : done.length / tasks.length;

    // Set of days that have at least one completion.
    final completedDays = <DateTime>{};
    for (final t in done) {
      final c = t.completedAt;
      if (c != null) completedDays.add(_day(c));
    }

    final streak = _streak(completedDays);
    final week = _lastSevenDays(done);
    final maxWeek = week.fold<int>(1, (m, e) => e.count > m ? e.count : m);

    final byContext = <TaskContext, int>{};
    for (final t in done) {
      byContext[t.context] = (byContext[t.context] ?? 0) + 1;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Insets.gutter,
        Insets.lg,
        Insets.gutter,
        Insets.xxxl,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                value: '${done.length}',
                label: 'Đã xong',
                icon: Icons.task_alt_rounded,
                color: theme.colorScheme.primary,
              ),
            ),
            const Gap(Insets.md),
            Expanded(
              child: _StatCard(
                value: '$open',
                label: 'Còn lại',
                icon: Icons.radio_button_unchecked_rounded,
                color: theme.colorScheme.tertiary,
              ),
            ),
            const Gap(Insets.md),
            Expanded(
              child: _StatCard(
                value: '${(rate * 100).round()}%',
                label: 'Hoàn thành',
                icon: Icons.pie_chart_rounded,
                color: theme.colorScheme.secondary,
              ),
            ),
          ],
        ),
        const Gap(Insets.lg),
        _StreakCard(streak: streak),
        const Gap(Insets.lg),
        _Panel(
          title: '7 ngày qua',
          child: SizedBox(
            height: 140,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in week)
                  Expanded(
                    child: _DayBar(
                      count: d.count,
                      max: maxWeek,
                      label: d.label,
                      isToday: d.isToday,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Gap(Insets.lg),
        if (done.isNotEmpty)
          _Panel(
            title: 'Theo ngữ cảnh',
            child: Column(
              children: [
                for (final c in TaskContext.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _ContextRow(
                      context: c,
                      count: byContext[c] ?? 0,
                      total: done.length,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  int _streak(Set<DateTime> days) {
    if (days.isEmpty) return 0;
    final today = _day(DateTime.now());
    var cursor = today;
    // Allow "today not done yet": start from yesterday if today is empty.
    if (!days.contains(cursor)) {
      cursor = today.subtract(const Duration(days: 1));
      if (!days.contains(cursor)) return 0;
    }
    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  List<_DayCount> _lastSevenDays(List<TaskRow> done) {
    final today = _day(DateTime.now());
    final counts = <DateTime, int>{};
    for (final t in done) {
      final c = t.completedAt;
      if (c == null) continue;
      final d = _day(c);
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final result = <_DayCount>[];
    for (var i = 6; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      result.add(
        _DayCount(
          count: counts[d] ?? 0,
          label: DateFormat.E('vi').format(d),
          isToday: i == 0,
        ),
      );
    }
    return result;
  }
}

class _DayCount {
  _DayCount({required this.count, required this.label, required this.isToday});
  final int count;
  final String label;
  final bool isToday;
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Insets.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: Radii.brLg,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const Gap(Insets.sm),
          Text(value, style: theme.textTheme.headlineSmall),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = streak > 0;
    return Container(
      padding: const EdgeInsets.all(Insets.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: active
              ? [
                  const Color(0xFFFF8A65).withValues(alpha: 0.22),
                  const Color(0xFFFFB74D).withValues(alpha: 0.12),
                ]
              : [
                  theme.colorScheme.surfaceContainerLow,
                  theme.colorScheme.surfaceContainerLow,
                ],
        ),
        borderRadius: Radii.brLg,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Text(
            active ? '🔥' : '🌱',
            style: const TextStyle(fontSize: 38),
          ),
          const Gap(Insets.lg),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                active ? '$streak ngày liên tục' : 'Chưa có chuỗi',
                style: theme.textTheme.titleLarge,
              ),
              const Gap(Insets.xxs),
              Text(
                active
                    ? 'Giữ phong độ — hoàn thành 1 việc mỗi ngày!'
                    : 'Hoàn thành 1 việc hôm nay để bắt đầu.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.count,
    required this.max,
    required this.label,
    required this.isToday,
  });

  final int count;
  final int max;
  final String label;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fraction = max == 0 ? 0.0 : count / max;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (count > 0)
          Text(
            '$count',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        const Gap(2),
        TweenAnimationBuilder<double>(
          duration: Motion.slow,
          curve: Motion.emphasized,
          tween: Tween(begin: 0, end: fraction),
          builder: (_, value, _) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            height: 8 + value * 88,
            decoration: BoxDecoration(
              color: isToday
                  ? theme.colorScheme.primary
                  : theme.colorScheme.primary.withValues(alpha: 0.4),
              borderRadius: Radii.brSm,
            ),
          ),
        ),
        const Gap(Insets.xs),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: isToday
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ContextRow extends StatelessWidget {
  const _ContextRow({
    required this.context,
    required this.count,
    required this.total,
  });

  final TaskContext context;
  final int count;
  final int total;

  @override
  Widget build(BuildContext ctx) {
    final theme = Theme.of(ctx);
    final fraction = total == 0 ? 0.0 : count / total;
    return Row(
      children: [
        Icon(context.icon, size: 18, color: context.color),
        const Gap(Insets.sm),
        SizedBox(width: 72, child: Text(context.label)),
        Expanded(
          child: ClipRRect(
            borderRadius: Radii.brPill,
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation(context.color),
            ),
          ),
        ),
        const Gap(Insets.md),
        Text('$count', style: theme.textTheme.labelMedium),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Insets.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: Radii.brLg,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const Gap(Insets.md),
          child,
        ],
      ),
    );
  }
}
