import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/enums.dart';
import '../local/database.dart';
import '../remote/sync_service.dart';

/// Sentinel so [TaskRepository.update] can distinguish "leave tags unchanged"
/// from "clear tags to null".
const Object _noChange = Object();

/// All task persistence goes through here. Returns Drift's reactive streams so
/// the UI updates automatically when the local DB changes.
class TaskRepository {
  TaskRepository(this._db, this._uuid, [this._sync]);

  final AppDatabase _db;
  final Uuid _uuid;
  final SyncService? _sync;

  /// Watch non-deleted tasks, optionally filtered by [context].
  Stream<List<TaskRow>> watchTasks({TaskContext? context}) {
    final query = _db.select(_db.tasks)
      ..where((t) => t.isDeleted.equals(false));
    if (context != null) {
      query.where((t) => t.context.equalsValue(context));
    }
    query.orderBy([
      (t) => OrderingTerm(expression: t.status),
      (t) => OrderingTerm(expression: t.priority, mode: OrderingMode.desc),
      (t) => OrderingTerm(expression: t.dueAt),
    ]);
    return query.watch();
  }

  /// Tasks due on or before [day] (overdue + due today) that aren't done.
  Stream<List<TaskRow>> watchDueBy(DateTime day) {
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59);
    final query = _db.select(_db.tasks)
      ..where((t) => t.isDeleted.equals(false))
      ..where((t) => t.status.equalsValue(TaskStatus.done).not())
      ..where((t) => t.dueAt.isSmallerOrEqualValue(end))
      ..orderBy([
        (t) => OrderingTerm(expression: t.dueAt),
        (t) => OrderingTerm(expression: t.priority, mode: OrderingMode.desc),
      ]);
    return query.watch();
  }

  Future<String> create({
    required String title,
    required TaskContext context,
    String? note,
    Priority priority = Priority.medium,
    DateTime? dueAt,
    DateTime? remindAt,
    Recurrence recurrence = Recurrence.none,
    String? tags,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await _db
        .into(_db.tasks)
        .insert(
          TasksCompanion.insert(
            id: id,
            title: title,
            note: Value(note),
            context: context,
            priority: Value(priority),
            dueAt: Value(dueAt),
            remindAt: Value(remindAt),
            recurrence: Value(recurrence),
            tags: Value(tags),
            createdAt: now,
            updatedAt: now,
          ),
        );
    _sync?.requestSync();
    return id;
  }

  Future<void> update(
    String id, {
    String? title,
    String? note,
    TaskContext? context,
    Priority? priority,
    TaskStatus? status,
    DateTime? dueAt,
    DateTime? remindAt,
    Recurrence? recurrence,
    Object? tags = _noChange,
  }) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        title: title == null ? const Value.absent() : Value(title),
        note: note == null ? const Value.absent() : Value(note),
        context: context == null ? const Value.absent() : Value(context),
        priority: priority == null ? const Value.absent() : Value(priority),
        status: status == null ? const Value.absent() : Value(status),
        dueAt: dueAt == null ? const Value.absent() : Value(dueAt),
        remindAt: remindAt == null ? const Value.absent() : Value(remindAt),
        recurrence: recurrence == null
            ? const Value.absent()
            : Value(recurrence),
        tags: identical(tags, _noChange)
            ? const Value.absent()
            : Value(tags as String?),
        updatedAt: Value(DateTime.now()),
      ),
    );
    _sync?.requestSync();
  }

  /// Toggle completion. Completing stamps [completedAt] (for stats/streak) and,
  /// for a recurring task, spawns the next occurrence with its subtasks reset.
  Future<void> toggleDone(TaskRow task) async {
    if (task.status.isDone) {
      await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          status: const Value(TaskStatus.todo),
          completedAt: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );
    } else {
      final now = DateTime.now();
      await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          status: const Value(TaskStatus.done),
          completedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      if (task.recurrence != Recurrence.none) {
        await _spawnNext(task);
      }
    }
    _sync?.requestSync();
  }

  /// Create the next occurrence of a recurring [task], cloning its subtasks
  /// (unchecked) so the routine carries forward.
  Future<void> _spawnNext(TaskRow task) async {
    final base = task.dueAt ?? DateTime.now();
    final next = task.recurrence.next(base);
    if (next == null) return;
    final newId = await create(
      title: task.title,
      context: task.context,
      note: task.note,
      priority: task.priority,
      dueAt: next,
      recurrence: task.recurrence,
      tags: task.tags,
    );
    final subs = await (_db.select(_db.subtasks)
          ..where((s) => s.taskId.equals(task.id))
          ..where((s) => s.isDeleted.equals(false))
          ..orderBy([(s) => OrderingTerm(expression: s.sortOrder)]))
        .get();
    final now = DateTime.now();
    for (final s in subs) {
      await _db
          .into(_db.subtasks)
          .insert(
            SubtasksCompanion.insert(
              id: _uuid.v4(),
              taskId: newId,
              title: s.title,
              sortOrder: Value(s.sortOrder),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  /// Soft delete: keep a tombstone so a future sync layer can propagate it.
  Future<void> softDelete(String id) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
    _sync?.requestSync();
  }
}
