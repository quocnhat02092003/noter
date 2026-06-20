import 'dart:async';

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/enums.dart';
import '../local/database.dart';
import 'supabase_config.dart';

class SyncService {
  SyncService(this._db, this._client);

  final AppDatabase _db;
  final SupabaseClient? _client;

  Timer? _timer;
  bool _syncing = false;

  bool get canSync =>
      SupabaseConfig.isConfigured && _client?.auth.currentUser != null;

  void requestSync() {
    if (!canSync) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 600), () {
      unawaited(syncAll());
    });
  }

  Future<void> syncAll() async {
    final client = _client;
    final userId = client?.auth.currentUser?.id;
    if (_syncing || client == null || userId == null) return;

    _syncing = true;
    try {
      await _pull(client, userId);
      await _push(client, userId);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _pull(SupabaseClient client, String userId) async {
    final tasks = await client.from('tasks').select().eq('user_id', userId);
    final notes = await client.from('notes').select().eq('user_id', userId);
    final strokes = await client
        .from('ink_strokes')
        .select()
        .eq('user_id', userId);
    final links = await client
        .from('task_note_links')
        .select()
        .eq('user_id', userId);

    await _db.transaction(() async {
      for (final row in tasks) {
        await _upsertTask(Map<String, dynamic>.from(row));
      }
      for (final row in notes) {
        await _upsertNote(Map<String, dynamic>.from(row));
      }
      for (final row in strokes) {
        await _upsertStroke(Map<String, dynamic>.from(row));
      }
      for (final row in links) {
        await _upsertLink(Map<String, dynamic>.from(row));
      }
    });
  }

  Future<void> _push(SupabaseClient client, String userId) async {
    final tasks = await _db.select(_db.tasks).get();
    final notes = await _db.select(_db.notes).get();
    final strokes = await _db.select(_db.inkStrokes).get();
    final links = await _db.select(_db.taskNoteLinks).get();

    if (tasks.isNotEmpty) {
      await client
          .from('tasks')
          .upsert(tasks.map((row) => _taskToRemote(row, userId)).toList());
    }
    if (notes.isNotEmpty) {
      await client
          .from('notes')
          .upsert(notes.map((row) => _noteToRemote(row, userId)).toList());
    }
    if (strokes.isNotEmpty) {
      await client
          .from('ink_strokes')
          .upsert(strokes.map((row) => _strokeToRemote(row, userId)).toList());
    }
    if (links.isNotEmpty) {
      await client
          .from('task_note_links')
          .upsert(links.map((row) => _linkToRemote(row, userId)).toList());
    }
  }

  Future<void> _upsertTask(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final remoteUpdatedAt = _date(row['updated_at']);
    final local = await (_db.select(
      _db.tasks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (local != null && !remoteUpdatedAt.isAfter(local.updatedAt)) return;

    await _db
        .into(_db.tasks)
        .insertOnConflictUpdate(
          TasksCompanion.insert(
            id: id,
            title: row['title'] as String? ?? '',
            note: Value(row['note'] as String?),
            context: _enumValue(TaskContext.values, row['context']),
            status: Value(_enumValue(TaskStatus.values, row['status'])),
            priority: Value(_enumValue(Priority.values, row['priority'])),
            dueAt: Value(_nullableDate(row['due_at'])),
            remindAt: Value(_nullableDate(row['remind_at'])),
            createdAt: _date(row['created_at']),
            updatedAt: remoteUpdatedAt,
            isDeleted: Value(row['is_deleted'] == true),
          ),
        );
  }

  Future<void> _upsertNote(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final remoteUpdatedAt = _date(row['updated_at']);
    final local = await (_db.select(
      _db.notes,
    )..where((n) => n.id.equals(id))).getSingleOrNull();
    if (local != null && !remoteUpdatedAt.isAfter(local.updatedAt)) return;

    await _db
        .into(_db.notes)
        .insertOnConflictUpdate(
          NotesCompanion.insert(
            id: id,
            title: Value(row['title'] as String? ?? ''),
            type: _enumValue(NoteType.values, row['type']),
            contentText: Value(row['content_text'] as String?),
            contentPreview: Value(row['content_preview'] as String?),
            ocrText: Value(row['ocr_text'] as String?),
            context: _enumValue(TaskContext.values, row['context']),
            createdAt: _date(row['created_at']),
            updatedAt: remoteUpdatedAt,
            isDeleted: Value(row['is_deleted'] == true),
          ),
        );
  }

  Future<void> _upsertStroke(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final remoteUpdatedAt = _date(row['updated_at']);
    final local = await (_db.select(
      _db.inkStrokes,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    if (local != null && !remoteUpdatedAt.isAfter(local.updatedAt)) return;

    await _db
        .into(_db.inkStrokes)
        .insertOnConflictUpdate(
          InkStrokesCompanion.insert(
            id: id,
            noteId: row['note_id'] as String,
            pageIndex: Value(row['page_index'] as int? ?? 0),
            pointsJson: row['points_json'] as String? ?? '[]',
            color: row['color'] as int? ?? 0xFF111111,
            strokeWidth: Value((row['stroke_width'] as num?)?.toDouble() ?? 4),
            createdAt: _date(row['created_at']),
            updatedAt: remoteUpdatedAt,
            isDeleted: Value(row['is_deleted'] == true),
          ),
        );
  }

  Future<void> _upsertLink(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final remoteUpdatedAt = _date(row['updated_at']);
    final local = await (_db.select(
      _db.taskNoteLinks,
    )..where((l) => l.id.equals(id))).getSingleOrNull();
    if (local != null && !remoteUpdatedAt.isAfter(local.updatedAt)) return;

    await _db
        .into(_db.taskNoteLinks)
        .insertOnConflictUpdate(
          TaskNoteLinksCompanion.insert(
            id: id,
            taskId: row['task_id'] as String,
            noteId: row['note_id'] as String,
            createdAt: _date(row['created_at']),
            updatedAt: remoteUpdatedAt,
            isDeleted: Value(row['is_deleted'] == true),
          ),
        );
  }

  Map<String, dynamic> _taskToRemote(TaskRow row, String userId) => {
    'id': row.id,
    'user_id': userId,
    'title': row.title,
    'note': row.note,
    'context': row.context.index,
    'status': row.status.index,
    'priority': row.priority.index,
    'due_at': row.dueAt?.toUtc().toIso8601String(),
    'remind_at': row.remindAt?.toUtc().toIso8601String(),
    'created_at': row.createdAt.toUtc().toIso8601String(),
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'is_deleted': row.isDeleted,
  };

  Map<String, dynamic> _noteToRemote(NoteRow row, String userId) => {
    'id': row.id,
    'user_id': userId,
    'title': row.title,
    'type': row.type.index,
    'content_text': row.contentText,
    'content_preview': row.contentPreview,
    'ocr_text': row.ocrText,
    'context': row.context.index,
    'created_at': row.createdAt.toUtc().toIso8601String(),
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'is_deleted': row.isDeleted,
  };

  Map<String, dynamic> _strokeToRemote(InkStrokeRow row, String userId) => {
    'id': row.id,
    'user_id': userId,
    'note_id': row.noteId,
    'page_index': row.pageIndex,
    'points_json': row.pointsJson,
    'color': row.color,
    'stroke_width': row.strokeWidth,
    'created_at': row.createdAt.toUtc().toIso8601String(),
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'is_deleted': row.isDeleted,
  };

  Map<String, dynamic> _linkToRemote(TaskNoteLinkRow row, String userId) => {
    'id': row.id,
    'user_id': userId,
    'task_id': row.taskId,
    'note_id': row.noteId,
    'created_at': row.createdAt.toUtc().toIso8601String(),
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'is_deleted': row.isDeleted,
  };

  T _enumValue<T>(List<T> values, Object? value) {
    final index = value is int ? value : int.tryParse('$value') ?? 0;
    final safeIndex = index.clamp(0, values.length - 1).toInt();
    return values[safeIndex];
  }

  DateTime _date(Object? value) =>
      _nullableDate(value) ?? DateTime.fromMillisecondsSinceEpoch(0);

  DateTime? _nullableDate(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    return DateTime.tryParse('$value')?.toLocal();
  }
}
