import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/design.dart';
import '../../../core/enums.dart';
import '../../../data/local/database.dart';
import '../../../data/providers.dart';
import '../../../shared/animated_check.dart';
import '../../../shared/context_badge.dart';
import '../../../shared/tags.dart';
import '../task_editor_sheet.dart';
import '../task_providers.dart';

/// A task as a soft, lifted card: a context-colored accent rail, an animated
/// completion control, the title, and a compact meta row (context, due, note).
/// Swipe left to delete.
class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.task});

  final TaskRow task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = task.status.isDone;
    final overdue =
        !done && task.dueAt != null && task.dueAt!.isBefore(DateTime.now());
    final accent = task.context.color;

    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Dismissible(
        key: ValueKey(task.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: Insets.xxl),
          decoration: BoxDecoration(
            color: theme.colorScheme.errorContainer,
            borderRadius: Radii.brLg,
          ),
          child: Icon(
            Icons.delete_outline_rounded,
            color: theme.colorScheme.onErrorContainer,
          ),
        ),
        onDismissed: (_) =>
            ref.read(taskRepositoryProvider).softDelete(task.id),
        child: AnimatedOpacity(
          duration: Motion.fast,
          opacity: done ? 0.6 : 1,
          child: Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: Radii.brLg,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showTaskEditor(context, existing: task),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: Radii.brLg,
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                  ),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 5, color: accent),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 12, 14, 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedCheck(
                                value: done,
                                color: accent,
                                onChanged: (_) => ref
                                    .read(taskRepositoryProvider)
                                    .toggleDone(task),
                              ),
                              const Gap(Insets.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        task.title,
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              decoration: done
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: done
                                                  ? theme
                                                        .colorScheme
                                                        .onSurfaceVariant
                                                  : null,
                                            ),
                                      ),
                                    ),
                                    const Gap(Insets.sm),
                                    Wrap(
                                      spacing: Insets.sm,
                                      runSpacing: Insets.xs,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        ContextBadge(context: task.context),
                                        if (task.dueAt != null)
                                          _DueChip(
                                            due: task.dueAt!,
                                            overdue: overdue,
                                          ),
                                        if (task.recurrence != Recurrence.none)
                                          Icon(
                                            Icons.repeat_rounded,
                                            size: 15,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        _SubtaskMeta(taskId: task.id),
                                        for (final t in parseTags(task.tags))
                                          _TagChip(label: t),
                                        if ((task.note ?? '').trim().isNotEmpty)
                                          Icon(
                                            Icons.notes_rounded,
                                            size: 15,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (task.priority == Priority.high ||
                                  task.priority == Priority.urgent) ...[
                                const Gap(Insets.sm),
                                _PriorityFlag(priority: task.priority),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DueChip extends StatelessWidget {
  const _DueChip({required this.due, required this.overdue});

  final DateTime due;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = overdue
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          overdue ? Icons.warning_amber_rounded : Icons.schedule_rounded,
          size: 14,
          color: color,
        ),
        const Gap(3),
        Text(
          _label(due, overdue),
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: overdue ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  String _label(DateTime due, bool overdue) {
    final now = DateTime.now();
    final isToday =
        due.year == now.year && due.month == now.month && due.day == now.day;
    final time = DateFormat('HH:mm').format(due);
    if (overdue) return 'Quá hạn · $time';
    if (isToday) return 'Hôm nay · $time';
    return '${DateFormat('dd/MM').format(due)} · $time';
  }
}

/// Compact "✓ 2/5" subtask progress, hidden when a task has no subtasks.
class _SubtaskMeta extends ConsumerWidget {
  const _SubtaskMeta({required this.taskId});
  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs = ref.watch(subtasksProvider(taskId)).valueOrNull ?? const [];
    if (subs.isEmpty) return const SizedBox.shrink();
    final done = subs.where((s) => s.isDone).length;
    final theme = Theme.of(context);
    final complete = done == subs.length;
    final color = complete
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          complete
              ? Icons.check_circle_rounded
              : Icons.checklist_rtl_rounded,
          size: 14,
          color: color,
        ),
        const Gap(3),
        Text(
          '$done/${subs.length}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: Radii.brPill,
      ),
      child: Text(
        '#$label',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _PriorityFlag extends StatelessWidget {
  const _PriorityFlag({required this.priority});

  final Priority priority;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: priority.color.withValues(alpha: 0.14),
        borderRadius: Radii.brPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_rounded, size: 12, color: priority.color),
          const Gap(3),
          Text(
            priority.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: priority.color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
