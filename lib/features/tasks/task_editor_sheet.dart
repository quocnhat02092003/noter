import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/design.dart';
import '../../core/enums.dart';
import '../../data/local/database.dart';
import '../../data/providers.dart';
import '../notes/note_navigation.dart';
import '../notes/note_providers.dart';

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
  late TaskContext _context;
  late Priority _priority;
  DateTime? _dueAt;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _context = e?.context ?? widget.initialContext ?? TaskContext.personal;
    _priority = e?.priority ?? Priority.medium;
    _dueAt = e?.dueAt;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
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
    if (_isEditing) {
      await repo.update(
        widget.existing!.id,
        title: title,
        note: note,
        context: _context,
        priority: _priority,
        dueAt: _dueAt,
      );
    } else {
      await repo.create(
        title: title,
        context: _context,
        note: note,
        priority: _priority,
        dueAt: _dueAt,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          Insets.gutter, Insets.xs, Insets.gutter, Insets.xl),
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
            autofocus: !_isEditing,
            textInputAction: TextInputAction.next,
            style: theme.textTheme.titleMedium,
            decoration: const InputDecoration(hintText: 'Bạn cần làm gì?'),
          ),
          const Gap(Insets.md),
          TextField(
            controller: _noteCtrl,
            minLines: 1,
            maxLines: 4,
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
                  avatar: Icon(c.icon,
                      size: 18, color: _context == c ? c.color : null),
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
          if (_isEditing) _linkedNotes(),
          const Gap(Insets.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _save,
              icon: Icon(_isEditing ? Icons.check_rounded : Icons.add_rounded),
              label: Text(_isEditing ? 'Lưu thay đổi' : 'Thêm việc'),
            ),
          ),
        ],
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
              horizontal: Insets.lg, vertical: Insets.md),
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
                Icon(Icons.add_rounded,
                    size: 18, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
