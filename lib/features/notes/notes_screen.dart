import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/design.dart';
import '../../core/enums.dart';
import '../../data/local/database.dart';
import '../../data/providers.dart';
import '../../shared/context_badge.dart';
import '../../shared/empty_state.dart';
import 'note_navigation.dart';
import 'note_providers.dart';
import 'note_search_screen.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: notes.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lỗi: $e')),
          data: (list) {
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _NotesHeader(
                    count: list.length,
                    onSearch: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NoteSearchScreen(),
                      ),
                    ),
                  ),
                ),
                if (list.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.note_alt_rounded,
                      title: 'Chưa có ghi chú',
                      message: 'Tạo ghi chú chữ hoặc bản vẽ tay bằng nút +.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      Insets.gutter,
                      Insets.md,
                      Insets.gutter,
                      Insets.scrollBottom,
                    ),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: Insets.md,
                            crossAxisSpacing: Insets.md,
                            childAspectRatio: 0.82,
                          ),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _NoteCard(note: list[i]),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotesHeader extends StatelessWidget {
  const _NotesHeader({required this.count, required this.onSearch});

  final int count;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.gutter,
        Insets.lg,
        Insets.gutter,
        Insets.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ghi chú', style: theme.textTheme.headlineMedium),
                const Gap(Insets.xs),
                Text(
                  count == 0 ? 'Chưa có ghi chú' : '$count ghi chú',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: onSearch,
            tooltip: 'Tìm kiếm (cả chữ viết tay)',
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard({required this.note});
  final NoteRow note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = note.context.color;
    final preview = (note.contentPreview ?? note.contentText)?.trim();
    final isInk = note.type == NoteType.ink;
    final body = isInk
        ? (note.ocrText?.trim().isNotEmpty == true
              ? note.ocrText!.trim()
              : 'Bản vẽ tay')
        : (preview?.isNotEmpty == true ? preview! : 'Ghi chú trống');

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: Radii.brLg,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openNote(context, note),
        onLongPress: () => _confirmDelete(context, ref),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: Radii.brLg,
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: Radii.brSm,
                    ),
                    child: Icon(note.type.icon, size: 20, color: accent),
                  ),
                  const Spacer(),
                  Text(
                    DateFormat('dd/MM').format(note.updatedAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Gap(Insets.md),
              Text(
                note.title.trim().isEmpty ? 'Không tiêu đề' : note.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              const Gap(Insets.xs),
              Expanded(
                child: Text(
                  body.replaceAll('\n', ' '),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle:
                        (isInk && note.ocrText?.trim().isNotEmpty != true)
                        ? FontStyle.italic
                        : null,
                  ),
                ),
              ),
              const Gap(Insets.sm),
              ContextDot(context: note.context),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xoá ghi chú?'),
        content: const Text('Ghi chú sẽ bị xoá khỏi danh sách.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(noteRepositoryProvider).softDelete(note.id);
    }
  }
}

/// Bottom sheet to choose note type + context, then create and open it.
Future<void> showCreateNoteSheet(BuildContext context, WidgetRef ref) async {
  TaskContext selected = TaskContext.personal;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final theme = Theme.of(sheetContext);
          Future<void> create(NoteType type) async {
            final id = await ref
                .read(noteRepositoryProvider)
                .create(type: type, context: selected);
            if (!sheetContext.mounted) return;
            Navigator.of(sheetContext).pop();
            final note = await ref.read(noteRepositoryProvider).getById(id);
            if (note == null || !context.mounted) return;
            openNote(context, note);
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.gutter,
              Insets.xs,
              Insets.gutter,
              Insets.xxxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ghi chú mới', style: theme.textTheme.titleLarge),
                const Gap(Insets.xl),
                Text(
                  'NGỮ CẢNH',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const Gap(Insets.md),
                Wrap(
                  spacing: Insets.sm,
                  children: [
                    for (final c in TaskContext.values)
                      ChoiceChip(
                        label: Text(c.label),
                        avatar: Icon(
                          c.icon,
                          size: 18,
                          color: selected == c ? c.color : null,
                        ),
                        selected: selected == c,
                        selectedColor: c.color.withValues(alpha: 0.16),
                        onSelected: (_) => setSheetState(() => selected = c),
                      ),
                  ],
                ),
                const Gap(Insets.xl),
                Text(
                  'LOẠI GHI CHÚ',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const Gap(Insets.md),
                Row(
                  children: [
                    Expanded(
                      child: _CreateOption(
                        icon: Icons.notes_rounded,
                        label: 'Ghi chú chữ',
                        description: 'Văn bản định dạng',
                        accent: selected.color,
                        onTap: () => create(NoteType.text),
                      ),
                    ),
                    const Gap(Insets.md),
                    Expanded(
                      child: _CreateOption(
                        icon: Icons.draw_rounded,
                        label: 'Vẽ tay',
                        description: 'Canvas vô hạn',
                        accent: selected.color,
                        filled: true,
                        onTap: () => create(NoteType.ink),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _CreateOption extends StatelessWidget {
  const _CreateOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.accent,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final String description;
  final Color accent;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = filled
        ? accent.withValues(alpha: 0.16)
        : theme.colorScheme.surfaceContainer;
    return Material(
      color: bg,
      borderRadius: Radii.brLg,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: Radii.brLg,
            border: Border.all(
              color: filled
                  ? accent.withValues(alpha: 0.5)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accent, size: 28),
              const Gap(Insets.md),
              Text(label, style: theme.textTheme.titleMedium),
              const Gap(Insets.xxs),
              Text(
                description,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
