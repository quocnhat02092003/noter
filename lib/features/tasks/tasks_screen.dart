import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/design.dart';
import '../../core/enums.dart';
import '../../shared/empty_state.dart';
import '../../shared/section_header.dart';
import 'stats_screen.dart';
import 'task_providers.dart';
import 'widgets/task_tile.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(taskFilterProvider);
    final tasks = ref.watch(filteredTasksProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: tasks.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lỗi: $e')),
          data: (list) {
            final open = list.where((t) => !t.status.isDone).toList();
            final done = list.where((t) => t.status.isDone).toList();
            final ratio = list.isEmpty ? 0.0 : done.length / list.length;

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _TasksHeader(
                    openCount: open.length,
                    doneCount: done.length,
                    ratio: ratio,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _FilterBar(
                    selected: filter,
                    onSelect: (c) =>
                        ref.read(taskFilterProvider.notifier).state = c,
                  ),
                ),
                const SliverToBoxAdapter(child: _TagFilterBar()),
                if (list.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.checklist_rounded,
                      title: 'Chưa có công việc',
                      message: 'Nhấn nút + để thêm việc đầu tiên.',
                    ),
                  )
                else ...[
                  if (open.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        Insets.gutter,
                        Insets.md,
                        Insets.gutter,
                        0,
                      ),
                      sliver: SliverList.builder(
                        itemCount: open.length,
                        itemBuilder: (_, i) => TaskTile(task: open[i]),
                      ),
                    ),
                  if (done.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Hoàn thành',
                        count: done.length,
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Insets.gutter,
                      ),
                      sliver: SliverList.builder(
                        itemCount: done.length,
                        itemBuilder: (_, i) => TaskTile(task: done[i]),
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(
                    child: SizedBox(height: Insets.scrollBottom),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TasksHeader extends StatelessWidget {
  const _TasksHeader({
    required this.openCount,
    required this.doneCount,
    required this.ratio,
  });

  final int openCount;
  final int doneCount;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = openCount + doneCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.gutter,
        Insets.lg,
        Insets.gutter,
        Insets.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Công việc',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Thống kê',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const StatsScreen()),
                ),
                icon: const Icon(Icons.insights_rounded),
              ),
            ],
          ),
          const Gap(Insets.xs),
          Text(
            total == 0 ? 'Chưa có việc nào' : 'Hoàn thành $doneCount / $total',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (total > 0) ...[
            const Gap(Insets.md),
            ClipRRect(
              borderRadius: Radii.brPill,
              child: TweenAnimationBuilder<double>(
                duration: Motion.slow,
                curve: Motion.emphasized,
                tween: Tween(begin: 0, end: ratio),
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: theme.colorScheme.surfaceContainerHigh,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onSelect});

  final TaskContext? selected;
  final ValueChanged<TaskContext?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
        children: [
          _Pill(
            label: 'Tất cả',
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final c in TaskContext.values)
            _Pill(
              label: c.label,
              color: c.color,
              selected: selected == c,
              onTap: () => onSelect(c),
            ),
        ],
      ),
    );
  }
}

/// Horizontal tag filter, shown only when at least one tag is in use.
class _TagFilterBar extends ConsumerWidget {
  const _TagFilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(allTagsProvider).valueOrNull ?? const [];
    if (tags.isEmpty) return const SizedBox.shrink();
    final selected = ref.watch(tagFilterProvider);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Insets.gutter, 0, Insets.gutter, 4),
        children: [
          _Pill(
            label: 'Mọi thẻ',
            selected: selected == null,
            onTap: () => ref.read(tagFilterProvider.notifier).state = null,
          ),
          for (final t in tags)
            _Pill(
              label: '#$t',
              selected: selected == t,
              onTap: () => ref.read(tagFilterProvider.notifier).state =
                  selected == t ? null : t,
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: Insets.sm),
      child: Center(
        child: AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.standard,
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.28 : 0.16,
                  )
                : theme.colorScheme.surfaceContainerLow,
            borderRadius: Radii.brPill,
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.7)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: Radii.brPill,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Insets.lg,
                  vertical: Insets.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (color != null) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const Gap(Insets.sm),
                    ],
                    Text(
                      label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: selected
                            ? (theme.brightness == Brightness.dark
                                  ? theme.colorScheme.onSurface
                                  : accent)
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
