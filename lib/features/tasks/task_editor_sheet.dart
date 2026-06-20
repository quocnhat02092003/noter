import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/design.dart';
import '../../core/enums.dart';
import '../../data/local/database.dart';
import '../../data/providers.dart';
import '../../shared/tags.dart';
import '../notes/note_navigation.dart';
import '../notes/note_providers.dart';
import 'task_providers.dart';

/// Bottom sheet to create or edit a task. Pass [existing] to edit.
Future<void> showTaskEditor(
  BuildContext context, {
  TaskRow? existing,
  TaskContext? initialContext,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: _TaskEditor(existing: existing, initialContext: initialContext),
    ),
  );
}

class _TaskEditor extends ConsumerStatefulWidget {
  const _TaskEditor({this.existing, this.initialContext});

  final TaskRow? existing;
  final TaskContext? initialContext;

  @override
  ConsumerState<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends ConsumerState<_TaskEditor> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _noteCtrl;
  final TextEditingController _tagCtrl = TextEditingController();
  late TaskContext _context;
  late Priority _priority;
  late Recurrence _recurrence;
  late List<String> _tags;
  DateTime? _dueAt;

  /// Subtasks collected before a new task exists (persisted on save). When
  /// editing, subtasks are managed live by [_LiveSubtasks] instead.
  final List<String> _newSubtasks = [];

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _context = e?.context ?? widget.initialContext ?? TaskContext.personal;
    _priority = e?.priority ?? Priority.medium;
    _recurrence = e?.recurrence ?? Recurrence.none;
    _tags = List.of(parseTags(e?.tags));
    _dueAt = e?.dueAt;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _tagCtrl.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final tag = raw.trim().replaceAll(',', ' ');
    if (tag.isEmpty) return;
    setState(() {
      if (!_tags.contains(tag)) _tags.add(tag);
      _tagCtrl.clear();
    });
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt ?? now),
    );
    setState(() {
      _dueAt = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 9,
        time?.minute ?? 0,
      );
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final repo = ref.read(taskRepositoryProvider);
    final note = _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim();
    final tags = encodeTags(_tags);
    if (_isEditing) {
      await repo.update(
        widget.existing!.id,
        title: title,
        note: note,
        context: _context,
        priority: _priority,
        dueAt: _dueAt,
        recurrence: _recurrence,
        tags: tags,
      );
    } else {
      final id = await repo.create(
        title: title,
        context: _context,
        note: note,
        priority: _priority,
        dueAt: _dueAt,
        recurrence: _recurrence,
        tags: tags,
      );
      final subRepo = ref.read(subtaskRepositoryProvider);
      for (var i = 0; i < _newSubtasks.length; i++) {
        await subRepo.add(id, _newSubtasks[i], sortOrder: i);
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          Insets.gutter,
          Insets.xs,
          Insets.gutter,
          Insets.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isEditing ? 'Sửa công việc' : 'Công việc mới',
              style: theme.textTheme.titleLarge,
            ),
            const Gap(Insets.xl),
            TextField(
              controller: _titleCtrl,
              textInputAction: TextInputAction.next,
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              style: theme.textTheme.titleMedium,
              decoration: const InputDecoration(hintText: 'Bạn cần làm gì?'),
            ),
            const Gap(Insets.md),
            TextField(
              controller: _noteCtrl,
              minLines: 1,
              maxLines: 4,
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              decoration: const InputDecoration(
                hintText: 'Thêm ghi chú (tuỳ chọn)',
              ),
            ),
            const Gap(Insets.xl),
            _label(context, 'NGỮ CẢNH'),
            const Gap(Insets.sm),
            Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              children: [
                for (final c in TaskContext.values)
                  ChoiceChip(
                    label: Text(c.label),
                    avatar: Icon(
                      c.icon,
                      size: 18,
                      color: _context == c ? c.color : null,
                    ),
                    selected: _context == c,
                    selectedColor: c.color.withValues(alpha: 0.16),
                    side: _context == c
                        ? BorderSide(color: c.color.withValues(alpha: 0.6))
                        : null,
                    onSelected: (_) => setState(() => _context = c),
                  ),
              ],
            ),
            const Gap(Insets.xl),
            _label(context, 'ƯU TIÊN'),
            const Gap(Insets.sm),
            Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              children: [
                for (final p in Priority.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: _priority == p,
                    selectedColor: p.color.withValues(alpha: 0.2),
                    side: _priority == p
                        ? BorderSide(color: p.color.withValues(alpha: 0.6))
                        : null,
                    onSelected: (_) => setState(() => _priority = p),
                  ),
              ],
            ),
            const Gap(Insets.xl),
            _label(context, 'HẠN HOÀN THÀNH'),
            const Gap(Insets.sm),
            _DueField(
              due: _dueAt,
              onPick: _pickDue,
              onClear: () => setState(() => _dueAt = null),
            ),
            const Gap(Insets.xl),
            _label(context, 'LẶP LẠI'),
            const Gap(Insets.sm),
            Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              children: [
                for (final r in Recurrence.values)
                  ChoiceChip(
                    label: Text(r.label),
                    avatar: Icon(r.icon, size: 16),
                    selected: _recurrence == r,
                    onSelected: (_) => setState(() => _recurrence = r),
                  ),
              ],
            ),
            const Gap(Insets.xl),
            _label(context, 'THẺ'),
            const Gap(Insets.sm),
            _tagsEditor(),
            const Gap(Insets.xl),
            _label(context, 'VIỆC CON'),
            const Gap(Insets.sm),
            if (_isEditing)
              _LiveSubtasks(taskId: widget.existing!.id)
            else
              _NewSubtasks(
                titles: _newSubtasks,
                onChanged: () => setState(() {}),
              ),
            if (_isEditing) _linkedNotes(),
            const Gap(Insets.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: Icon(
                  _isEditing ? Icons.check_rounded : Icons.add_rounded,
                ),
                label: Text(_isEditing ? 'Lưu thay đổi' : 'Thêm việc'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _tagsEditor() {
    final theme = Theme.of(context);
    final suggestions = ref
        .watch(allTagsProvider)
        .maybeWhen(orElse: () => const <String>[], data: (t) => t);
    final unused = suggestions
        .where((t) => !_tags.contains(t))
        .take(8)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_tags.isNotEmpty)
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.xs,
            children: [
              for (final t in _tags)
                InputChip(
                  label: Text('#$t'),
                  onDeleted: () => setState(() => _tags.remove(t)),
                ),
            ],
          ),
        TextField(
          controller: _tagCtrl,
          textInputAction: TextInputAction.done,
          onSubmitted: _addTag,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          decoration: InputDecoration(
            hintText: 'Thêm thẻ rồi nhấn Enter',
            prefixIcon: const Icon(Icons.tag_rounded),
            suffixIcon: IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _addTag(_tagCtrl.text),
            ),
          ),
        ),
        if (unused.isNotEmpty) ...[
          const Gap(Insets.sm),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.xs,
            children: [
              for (final t in unused)
                ActionChip(
                  label: Text('#$t', style: theme.textTheme.labelMedium),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _addTag(t),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _linkedNotes() {
    final notes = ref.watch(notesForTaskProvider(widget.existing!.id));
    return notes.maybeWhen(
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Gap(Insets.xl),
            _label(context, 'GHI CHÚ LIÊN KẾT'),
            const Gap(Insets.xs),
            for (final n in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(n.type.icon, color: n.context.color),
                title: Text(
                  n.title.trim().isEmpty ? 'Không tiêu đề' : n.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  openNote(context, n);
                },
              ),
          ],
        );
      },
    );
  }
}

/// Live subtask editor (editing an existing task): reads/writes immediately.
class _LiveSubtasks extends ConsumerStatefulWidget {
  const _LiveSubtasks({required this.taskId});
  final String taskId;

  @override
  ConsumerState<_LiveSubtasks> createState() => _LiveSubtasksState();
}

class _LiveSubtasksState extends ConsumerState<_LiveSubtasks> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final title = _ctrl.text.trim();
    if (title.isEmpty) return;
    ref.read(subtaskRepositoryProvider).add(widget.taskId, title);
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final subs = ref.watch(subtasksProvider(widget.taskId));
    return subs.maybeWhen(
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        final repo = ref.read(subtaskRepositoryProvider);
        final done = list.where((s) => s.isDone).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (list.isNotEmpty)
              _SubtaskProgress(done: done, total: list.length),
            for (final s in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Checkbox(
                      value: s.isDone,
                      visualDensity: VisualDensity.compact,
                      onChanged: (_) => repo.toggle(s),
                    ),
                    Expanded(
                      child: Text(
                        s.title,
                        style: TextStyle(
                          decoration: s.isDone
                              ? TextDecoration.lineThrough
                              : null,
                          color: s.isDone
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : null,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => repo.delete(s.id),
                    ),
                  ],
                ),
              ),
            _SubtaskAddField(controller: _ctrl, onAdd: _add),
          ],
        );
      },
    );
  }
}

/// In-memory subtask list for a not-yet-created task.
class _NewSubtasks extends StatefulWidget {
  const _NewSubtasks({required this.titles, required this.onChanged});
  final List<String> titles;
  final VoidCallback onChanged;

  @override
  State<_NewSubtasks> createState() => _NewSubtasksState();
}

class _NewSubtasksState extends State<_NewSubtasks> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final title = _ctrl.text.trim();
    if (title.isEmpty) return;
    widget.titles.add(title);
    _ctrl.clear();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widget.titles.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                const Icon(Icons.radio_button_unchecked, size: 18),
                const Gap(Insets.md),
                Expanded(child: Text(widget.titles[i])),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    widget.titles.removeAt(i);
                    widget.onChanged();
                  },
                ),
              ],
            ),
          ),
        _SubtaskAddField(controller: _ctrl, onAdd: _add),
      ],
    );
  }
}

class _SubtaskAddField extends StatelessWidget {
  const _SubtaskAddField({required this.controller, required this.onAdd});
  final TextEditingController controller;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => onAdd(),
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Thêm việc con',
        prefixIcon: const Icon(Icons.add_task_rounded),
        suffixIcon: IconButton(
          icon: const Icon(Icons.add_rounded),
          onPressed: onAdd,
        ),
      ),
    );
  }
}

class _SubtaskProgress extends StatelessWidget {
  const _SubtaskProgress({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = total == 0 ? 0.0 : done / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: Radii.brPill,
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          const Gap(Insets.md),
          Text('$done/$total', style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

/// Tappable field for the optional due date+time, with a clear affordance.
class _DueField extends StatelessWidget {
  const _DueField({
    required this.due,
    required this.onPick,
    required this.onClear,
  });

  final DateTime? due;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDue = due != null;
    return Material(
      color: theme.colorScheme.surfaceContainer,
      borderRadius: Radii.brMd,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPick,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Insets.lg,
            vertical: Insets.md,
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_rounded,
                size: 20,
                color: hasDue
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const Gap(Insets.md),
              Expanded(
                child: Text(
                  hasDue
                      ? DateFormat("EEE, dd/MM 'lúc' HH:mm", 'vi').format(due!)
                      : 'Chưa đặt hạn',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: hasDue
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (hasDue)
                IconButton(
                  tooltip: 'Xoá hạn',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 18),
                )
              else
                Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
