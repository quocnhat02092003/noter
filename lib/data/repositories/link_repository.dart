import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/database.dart';

/// Bidirectional links between tasks and notes. Backlinks are just the same
/// relation queried from the other side.
class LinkRepository {
  LinkRepository(this._db, this._uuid);

  final AppDatabase _db;
  final Uuid _uuid;

  Future<void> link(String taskId, String noteId) async {
    await _db.into(_db.taskNoteLinks).insert(
          TaskNoteLinksCompanion.insert(
            id: _uuid.v4(),
            taskId: taskId,
            noteId: noteId,
            createdAt: DateTime.now(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> unlink(String taskId, String noteId) async {
    await (_db.delete(_db.taskNoteLinks)
          ..where((l) => l.taskId.equals(taskId) & l.noteId.equals(noteId)))
        .go();
  }

  /// Notes linked to [taskId].
  Stream<List<NoteRow>> watchNotesForTask(String taskId) {
    final query = _db.select(_db.notes).join([
      innerJoin(
        _db.taskNoteLinks,
        _db.taskNoteLinks.noteId.equalsExp(_db.notes.id),
      ),
    ])
      ..where(_db.taskNoteLinks.taskId.equals(taskId))
      ..where(_db.notes.isDeleted.equals(false))
      ..orderBy([OrderingTerm.desc(_db.notes.updatedAt)]);
    return query.watch().map(
          (rows) => rows.map((r) => r.readTable(_db.notes)).toList(),
        );
  }

  /// Tasks linked to [noteId] (backlinks from a note).
  Stream<List<TaskRow>> watchTasksForNote(String noteId) {
    final query = _db.select(_db.tasks).join([
      innerJoin(
        _db.taskNoteLinks,
        _db.taskNoteLinks.taskId.equalsExp(_db.tasks.id),
      ),
    ])
      ..where(_db.taskNoteLinks.noteId.equals(noteId))
      ..where(_db.tasks.isDeleted.equals(false))
      ..orderBy([OrderingTerm.desc(_db.tasks.createdAt)]);
    return query.watch().map(
          (rows) => rows.map((r) => r.readTable(_db.tasks)).toList(),
        );
  }
}
