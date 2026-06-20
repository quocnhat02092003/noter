import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/database.dart';
import '../remote/sync_service.dart';

/// Persistence for a task's checklist items (subtasks).
class SubtaskRepository {
  SubtaskRepository(this._db, this._uuid, [this._sync]);

  final AppDatabase _db;
  final Uuid _uuid;
  final SyncService? _sync;

  Stream<List<SubtaskRow>> watchForTask(String taskId) {
    return (_db.select(_db.subtasks)
          ..where((s) => s.taskId.equals(taskId))
          ..where((s) => s.isDeleted.equals(false))
          ..orderBy([(s) => OrderingTerm(expression: s.sortOrder)]))
        .watch();
  }

  Future<List<SubtaskRow>> listForTask(String taskId) {
    return (_db.select(_db.subtasks)
          ..where((s) => s.taskId.equals(taskId))
          ..where((s) => s.isDeleted.equals(false))
          ..orderBy([(s) => OrderingTerm(expression: s.sortOrder)]))
        .get();
  }

  Future<void> add(String taskId, String title, {int sortOrder = 0}) async {
    final now = DateTime.now();
    await _db
        .into(_db.subtasks)
        .insert(
          SubtasksCompanion.insert(
            id: _uuid.v4(),
            taskId: taskId,
            title: title,
            sortOrder: Value(sortOrder),
            createdAt: now,
            updatedAt: now,
          ),
        );
    _sync?.requestSync();
  }

  Future<void> toggle(SubtaskRow subtask) async {
    await (_db.update(_db.subtasks)..where((s) => s.id.equals(subtask.id)))
        .write(
          SubtasksCompanion(
            isDone: Value(!subtask.isDone),
            updatedAt: Value(DateTime.now()),
          ),
        );
    _sync?.requestSync();
  }

  Future<void> rename(String id, String title) async {
    await (_db.update(_db.subtasks)..where((s) => s.id.equals(id))).write(
      SubtasksCompanion(title: Value(title), updatedAt: Value(DateTime.now())),
    );
    _sync?.requestSync();
  }

  Future<void> delete(String id) async {
    await (_db.update(_db.subtasks)..where((s) => s.id.equals(id))).write(
      SubtasksCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
    _sync?.requestSync();
  }
}
