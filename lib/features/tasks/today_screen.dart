import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/design.dart';
import '../../data/local/database.dart';
import '../../features/settings/settings_sheet.dart';
import '../../shared/empty_state.dart';
import '../../shared/section_header.dart';
import 'task_providers.dart';
import 'widgets/task_tile.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(todayTasksProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: tasks.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lỗi: $e')),
          data: (list) {
            final now = DateTime.now();
            final overdue = list.where((t) => t.dueAt!.isBefore(now)).toList();
            final today = list.where((t) => !t.dueAt!.isBefore(now)).toList();

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _TodayHeader(
                    overdueCount: overdue.length,
                    todayCount: today.length,
                  ),
                ),
                if (list.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.wb_sunny_rounded,
                      title: 'Một ngày thành thái',
                      message:
                          'Không có việc nào đến hạn hôm nay. Hãy tận hưởng ngày của bạn nhé!',
                    ),
                  )
                else ...[
                  if (overdue.isNotEmpty)
                    _TaskGroup(
                      title: 'Quá hạn',
                      count: overdue.length,
                      tasks: overdue,
                    ),
                  if (today.isNotEmpty)
                    _TaskGroup(
                      title: 'Hôm nay',
                      count: today.length,
                      tasks: today,
                    ),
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

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.overdueCount, required this.todayCount});

  final int overdueCount;
  final int todayCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final dateLabel = _capitalize(DateFormat("EEEE, d MMMM", 'vi').format(now));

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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(now.hour),
                      style: theme.textTheme.headlineMedium,
                    ),
                    const Gap(Insets.xxs),
                    Text(
                      dateLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => showSettingsSheet(context),
                tooltip: 'Cài đặt',
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          const Gap(Insets.lg),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: overdueCount,
                  label: 'Quá hạn',
                  color: theme.colorScheme.error,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
              const Gap(Insets.md),
              Expanded(
                child: _StatCard(
                  value: todayCount,
                  label: 'Đến hạn hôm nay',
                  color: theme.colorScheme.primary,
                  icon: Icons.today_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _greeting(int hour) {
    if (hour < 11) return 'Chào buổi sáng';
    if (hour < 14) return 'Chào buổi trưa';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
  });

  final int value;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = value == 0;
    final tint = muted ? theme.colorScheme.onSurfaceVariant : color;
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
          Row(
            children: [
              Icon(icon, size: 18, color: tint),
              const Spacer(),
              Text(
                '$value',
                style: theme.textTheme.headlineSmall?.copyWith(color: tint),
              ),
            ],
          ),
          const Gap(Insets.xs),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskGroup extends StatelessWidget {
  const _TaskGroup({
    required this.title,
    required this.count,
    required this.tasks,
  });

  final String title;
  final int count;
  final List<TaskRow> tasks;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionHeader(title: title, count: count),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.gutter),
          sliver: SliverList.builder(
            itemCount: tasks.length,
            itemBuilder: (_, i) => TaskTile(task: tasks[i]),
          ),
        ),
      ],
    );
  }
}
