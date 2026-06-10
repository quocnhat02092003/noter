import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enums.dart';
import '../../data/local/database.dart';
import '../../data/providers.dart';

/// Currently selected context filter on the Tasks tab (null = all contexts).
final taskFilterProvider = StateProvider<TaskContext?>((ref) => null);

/// Tasks for the Tasks tab, reacting to [taskFilterProvider].
final filteredTasksProvider = StreamProvider<List<TaskRow>>((ref) {
  final filter = ref.watch(taskFilterProvider);
  return ref.watch(taskRepositoryProvider).watchTasks(context: filter);
});

/// Overdue + due-today tasks for the Today tab.
final todayTasksProvider = StreamProvider<List<TaskRow>>((ref) {
  final now = DateTime.now();
  return ref.watch(taskRepositoryProvider).watchDueBy(now);
});
