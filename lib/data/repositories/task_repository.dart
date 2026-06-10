import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/enums.dart';
import '../local/database.dart';

/// All task persistence goes through here. Returns Drift's reactive streams so
/// the UI updates automatically when the local DB changes.
class TaskRepository {
  TaskRepository(this._db, this._uuid);

  final AppDatabase _db;
  final Uuid _uuid;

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
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await _db.into(_db.tasks).insert(
          TasksCompanion.insert(
            id: id,
            title: title,
            note: Value(note),
            context: context,
            priority: Value(priority),
            dueAt: Value(dueAt),
            remindAt: Value(remindAt),
            createdAt: now,
            updatedAt: now,
          ),
        );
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
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> toggleDone(TaskRow task) async {
    final next =
        task.status.isDone ? TaskStatus.todo : TaskStatus.done;
    await update(task.id, status: next);
  }

  /// Soft delete: keep a tombstone so a future sync layer can propagate it.
  Future<void> softDelete(String id) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
