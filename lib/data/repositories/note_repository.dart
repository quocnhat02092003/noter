import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/enums.dart';
import '../local/database.dart';

/// Persistence for text notes and hand-drawn ink notes.
class NoteRepository {
  NoteRepository(this._db, this._uuid);

  final AppDatabase _db;
  final Uuid _uuid;

  Stream<List<NoteRow>> watchNotes({TaskContext? context}) {
    final query = _db.select(_db.notes)
      ..where((n) => n.isDeleted.equals(false));
    if (context != null) {
      query.where((n) => n.context.equalsValue(context));
    }
    query.orderBy([
      (n) => OrderingTerm(expression: n.updatedAt, mode: OrderingMode.desc),
    ]);
    return query.watch();
  }

  Future<NoteRow?> getById(String id) {
    return (_db.select(_db.notes)..where((n) => n.id.equals(id)))
        .getSingleOrNull();
  }

  /// Full-text-ish search over title, plain-text preview and OCR'd handwriting.
  Stream<List<NoteRow>> searchNotes(String query) {
    final q = query.trim();
    if (q.isEmpty) return watchNotes();
    final like = '%$q%';
    return (_db.select(_db.notes)
          ..where((n) => n.isDeleted.equals(false))
          ..where((n) =>
              n.title.like(like) |
              n.contentPreview.like(like) |
              n.ocrText.like(like))
          ..orderBy([
            (n) =>
                OrderingTerm(expression: n.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<String> create({
    required NoteType type,
    required TaskContext context,
    String title = '',
    String? contentText,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await _db.into(_db.notes).insert(
          NotesCompanion.insert(
            id: id,
            title: Value(title),
            type: type,
            contentText: Value(contentText),
            context: context,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> update(
    String id, {
    String? title,
    String? contentText,
    String? contentPreview,
    TaskContext? context,
    NoteType? type,
  }) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        title: title == null ? const Value.absent() : Value(title),
        contentText:
            contentText == null ? const Value.absent() : Value(contentText),
        contentPreview: contentPreview == null
            ? const Value.absent()
            : Value(contentPreview),
        context: context == null ? const Value.absent() : Value(context),
        type: type == null ? const Value.absent() : Value(type),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Cache recognized handwriting text so the ink note becomes searchable.
  Future<void> updateOcrText(String id, String ocrText) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        ocrText: Value(ocrText),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> softDelete(String id) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ---- Ink strokes ----

  Stream<List<InkStrokeRow>> watchStrokes(String noteId) {
    return (_db.select(_db.inkStrokes)
          ..where((s) => s.noteId.equals(noteId))
          ..orderBy([(s) => OrderingTerm(expression: s.createdAt)]))
        .watch();
  }

  Future<void> addStroke({
    required String noteId,
    required String pointsJson,
    required int color,
    required double strokeWidth,
  }) async {
    await _db.into(_db.inkStrokes).insert(
          InkStrokesCompanion.insert(
            id: _uuid.v4(),
            noteId: noteId,
            pointsJson: pointsJson,
            color: color,
            strokeWidth: Value(strokeWidth),
            createdAt: DateTime.now(),
          ),
        );
    await _touch(noteId);
  }

  /// Remove the most recently added stroke (undo).
  Future<void> removeLastStroke(String noteId) async {
    final last = await (_db.select(_db.inkStrokes)
          ..where((s) => s.noteId.equals(noteId))
          ..orderBy([
            (s) => OrderingTerm(expression: s.createdAt, mode: OrderingMode.desc)
          ])
          ..limit(1))
        .getSingleOrNull();
    if (last != null) {
      await (_db.delete(_db.inkStrokes)..where((s) => s.id.equals(last.id)))
          .go();
      await _touch(noteId);
    }
  }

  Future<void> clearStrokes(String noteId) async {
    await (_db.delete(_db.inkStrokes)..where((s) => s.noteId.equals(noteId)))
        .go();
    await _touch(noteId);
  }

  Future<void> _touch(String noteId) async {
    await (_db.update(_db.notes)..where((n) => n.id.equals(noteId))).write(
      NotesCompanion(updatedAt: Value(DateTime.now())),
    );
  }
}
