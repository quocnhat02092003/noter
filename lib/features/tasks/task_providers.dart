import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../data/local/database.dart';
import '../../data/providers.dart';
import '../../shared/tags.dart';

/// Currently selected context filter on the Tasks tab (null = all contexts).
final taskFilterProvider = StateProvider<TaskContext?>((ref) => null);

/// Currently selected tag filter on the Tasks tab (null = all tags).
final tagFilterProvider = StateProvider<String?>((ref) => null);

/// Tasks for the Tasks tab, reacting to context + tag filters.
final filteredTasksProvider = StreamProvider<List<TaskRow>>((ref) {
  final context = ref.watch(taskFilterProvider);
  final tag = ref.watch(tagFilterProvider);
  final stream = ref.watch(taskRepositoryProvider).watchTasks(context: context);
  if (tag == null) return stream;
  return stream.map(
    (list) => list.where((t) => parseTags(t.tags).contains(tag)).toList(),
  );
});

/// Every distinct tag in use, for the filter bar.
final allTagsProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(taskRepositoryProvider).watchTasks().map((tasks) {
    final set = <String>{};
    for (final t in tasks) {
      set.addAll(parseTags(t.tags));
    }
    final list = set.toList()..sort();
    return list;
  });
});

/// Overdue + due-today tasks for the Today tab.
final todayTasksProvider = StreamProvider<List<TaskRow>>((ref) {
  final now = DateTime.now();
  return ref.watch(taskRepositoryProvider).watchDueBy(now);
});

/// All non-deleted tasks (open + done), used by the stats screen.
final allTasksProvider = StreamProvider<List<TaskRow>>((ref) {
  return ref.watch(taskRepositoryProvider).watchTasks();
});

/// Subtasks for a task, keyed by task id.
final subtasksProvider = StreamProvider.family<List<SubtaskRow>, String>((
  ref,
  taskId,
) {
  return ref.watch(subtaskRepositoryProvider).watchForTask(taskId);
});
