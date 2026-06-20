import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/enums.dart';

part 'database.g.dart';

/// Local task records. The local DB is the offline-first source of truth;
/// [updatedAt] + [isDeleted] (soft-delete tombstone) are already in place so a
/// cloud sync layer (Supabase/PowerSync) can be added later without a migration.
@DataClassName('TaskRow')
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get note => text().nullable()();
  IntColumn get context => intEnum<TaskContext>()();
  IntColumn get status =>
      intEnum<TaskStatus>().withDefault(const Constant(0))();
  IntColumn get priority =>
      intEnum<Priority>().withDefault(const Constant(1))();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get remindAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get recurrence =>
      intEnum<Recurrence>().withDefault(const Constant(0))();
  TextColumn get tags => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// A checklist item belonging to a [Tasks] row.
@DataClassName('SubtaskRow')
class Subtasks extends Table {
  TextColumn get id => text()();
  TextColumn get taskId =>
      text().references(Tasks, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Notes hold typed text and/or hand-drawn ink (via [InkStrokes]).
///
/// [contentText] stores the rich-text payload (Quill delta JSON for text notes).
/// [contentPreview] is a plain-text mirror used for list previews and search.
/// [ocrText] caches handwriting recognized from ink, so ink notes are
/// searchable too.
@DataClassName('NoteRow')
class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  IntColumn get type => intEnum<NoteType>()();
  TextColumn get contentText => text().nullable()();
  TextColumn get contentPreview => text().nullable()();
  TextColumn get ocrText => text().nullable()();
  IntColumn get context => intEnum<TaskContext>()();
  TextColumn get tags => text().nullable()();
  IntColumn get paperStyle =>
      intEnum<PaperStyle>().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Bidirectional link between a task and a note. Queried from either side to
/// show backlinks (Obsidian-style).
@DataClassName('TaskNoteLinkRow')
class TaskNoteLinks extends Table {
  TextColumn get id => text()();
  TextColumn get taskId =>
      text().references(Tasks, #id, onDelete: KeyAction.cascade)();
  TextColumn get noteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {taskId, noteId},
  ];
}

/// One pen stroke, stored as vector points (JSON) so ink stays crisp at any
/// zoom and can be OCR-indexed for handwriting search later.
@DataClassName('InkStrokeRow')
class InkStrokes extends Table {
  TextColumn get id => text()();
  TextColumn get noteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();
  IntColumn get pageIndex => integer().withDefault(const Constant(0))();
  TextColumn get pointsJson => text()();
  IntColumn get color => integer()();
  RealColumn get strokeWidth => real().withDefault(const Constant(4.0))();
  IntColumn get tool => intEnum<InkTool>().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Tasks, Notes, InkStrokes, TaskNoteLinks, Subtasks])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// In-memory database for tests.
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(notes, notes.contentPreview);
        await m.addColumn(notes, notes.ocrText);
        await m.createTable(taskNoteLinks);
      }
      if (from < 3) {
        final now = DateTime.now().millisecondsSinceEpoch;
        await customStatement(
          'ALTER TABLE task_note_links ADD COLUMN updated_at '
          'INTEGER NOT NULL DEFAULT $now',
        );
        await m.addColumn(taskNoteLinks, taskNoteLinks.isDeleted);
        await customStatement(
          'ALTER TABLE ink_strokes ADD COLUMN updated_at '
          'INTEGER NOT NULL DEFAULT $now',
        );
        await m.addColumn(inkStrokes, inkStrokes.isDeleted);
      }
      if (from < 4) {
        await m.addColumn(tasks, tasks.completedAt);
        await m.addColumn(tasks, tasks.recurrence);
        await m.addColumn(tasks, tasks.tags);
        await m.addColumn(notes, notes.tags);
        await m.addColumn(notes, notes.paperStyle);
        await m.addColumn(inkStrokes, inkStrokes.tool);
        await m.createTable(subtasks);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'noter.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
