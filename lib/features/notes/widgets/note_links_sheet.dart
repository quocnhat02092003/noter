import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/enums.dart';
import '../../../data/local/database.dart';
import '../../../data/providers.dart';
import '../../tasks/task_editor_sheet.dart';
import '../note_providers.dart';

/// Manage the tasks linked to a note: view backlinks, link an existing task,
/// or create-and-link a new one.
Future<void> showNoteLinksSheet(
  BuildContext context,
  WidgetRef ref,
  String noteId,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _NoteLinksSheet(noteId: noteId),
  );
}

class _NoteLinksSheet extends ConsumerWidget {
  const _NoteLinksSheet({required this.noteId});
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linked = ref.watch(tasksForNoteProvider(noteId));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Công việc liên kết',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          linked.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('Lỗi: $e'),
            data: (tasks) {
              if (tasks.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Chưa liên kết công việc nào.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                );
              }
              return Column(
                children: [
                  for (final t in tasks)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(t.context.icon, color: t.context.color),
                      title: Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(t.context.label),
                      trailing: IconButton(
                        tooltip: 'Bỏ liên kết',
                        icon: const Icon(Icons.link_off_rounded),
                        onPressed: () => ref
                            .read(linkRepositoryProvider)
                            .unlink(t.id, noteId),
                      ),
                      onTap: () => showTaskEditor(context, existing: t),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _linkExisting(context, ref),
                  icon: const Icon(Icons.add_link_rounded),
                  label: const Text('Liên kết việc có sẵn'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _createAndLink(context, ref),
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Tạo việc mới'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _linkExisting(BuildContext context, WidgetRef ref) async {
    final task = await _pickTask(context, ref);
    if (task == null) return;
    await ref.read(linkRepositoryProvider).link(task.id, noteId);
  }

  Future<void> _createAndLink(BuildContext context, WidgetRef ref) async {
    final note = await ref.read(noteRepositoryProvider).getById(noteId);
    if (!context.mounted) return;
    final title = await _promptTitle(context);
    if (title == null || title.trim().isEmpty) return;
    final taskId = await ref
        .read(taskRepositoryProvider)
        .create(
          title: title.trim(),
          context: note?.context ?? TaskContext.personal,
        );
    await ref.read(linkRepositoryProvider).link(taskId, noteId);
  }
}

/// Lets the user pick an existing (non-deleted) task. Returns null on cancel.
Future<TaskRow?> _pickTask(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<TaskRow>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => StreamBuilder<List<TaskRow>>(
      stream: ref.read(taskRepositoryProvider).watchTasks(),
      builder: (context, snapshot) {
        final tasks = snapshot.data ?? const [];
        if (tasks.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text('Chưa có công việc nào.')),
          );
        }
        return ListView(
          shrinkWrap: true,
          children: [
            for (final t in tasks)
              ListTile(
                leading: Icon(t.context.icon, color: t.context.color),
                title: Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(t.context.label),
                onTap: () => Navigator.of(context).pop(t),
              ),
          ],
        );
      },
    ),
  );
}

Future<String?> _promptTitle(BuildContext context) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Công việc mới'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Tiêu đề công việc'),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(ctrl.text),
          child: const Text('Tạo'),
        ),
      ],
    ),
  );
}
