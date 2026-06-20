// Smoke + unit tests for Noter.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noter/app/home_shell.dart';
import 'package:noter/core/enums.dart';
import 'package:noter/data/local/database.dart';
import 'package:noter/data/repositories/task_repository.dart';
import 'package:noter/features/notes/ink/ink_models.dart';
import 'package:noter/features/notes/note_providers.dart';
import 'package:noter/features/tasks/task_providers.dart';
import 'package:noter/shared/tags.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:uuid/uuid.dart';

void main() {
  setUpAll(() => initializeDateFormatting('vi'));

  testWidgets('App shell renders the four bottom-nav tabs',
      (WidgetTester tester) async {
    // Override data streams so the shell renders without touching the DB.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayTasksProvider.overrideWith((ref) => Stream.value(const <TaskRow>[])),
          filteredTasksProvider.overrideWith((ref) => Stream.value(const <TaskRow>[])),
          notesProvider.overrideWith((ref) => Stream.value(const <NoteRow>[])),
        ],
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump();

    expect(find.text('Hôm nay'), findsWidgets);
    expect(find.text('Việc'), findsWidgets);
    expect(find.text('Ghi chú'), findsWidgets);
    expect(find.text('Tài khoản'), findsWidgets);
  });

  test('TaskContext exposes a label for each value', () {
    for (final c in TaskContext.values) {
      expect(c.label, isNotEmpty);
    }
  });

  test('Tags parse and encode round-trip', () {
    expect(parseTags(null), isEmpty);
    expect(parseTags('  '), isEmpty);
    expect(parseTags('a, b ,c'), ['a', 'b', 'c']);
    expect(encodeTags(['a', 'a', 'b']), 'a, b');
    expect(encodeTags(const []), isNull);
  });

  test('Recurrence.next advances the due date', () {
    final d = DateTime(2026, 1, 31, 8, 0);
    expect(Recurrence.none.next(d), isNull);
    expect(Recurrence.daily.next(d), DateTime(2026, 2, 1, 8, 0));
    expect(Recurrence.weekly.next(DateTime(2026, 1, 1)), DateTime(2026, 1, 8));
  });

  test('Completing a recurring task spawns the next occurrence', () async {
    final db = AppDatabase.memory();
    final repo = TaskRepository(db, const Uuid());
    final due = DateTime(2026, 6, 20, 9);
    final id = await repo.create(
      title: 'Họp đầu ngày',
      context: TaskContext.company,
      dueAt: due,
      recurrence: Recurrence.daily,
    );
    final task =
        await (db.select(db.tasks)..where((t) => t.id.equals(id))).getSingle();

    await repo.toggleDone(task);

    final all = await (db.select(
      db.tasks,
    )..where((t) => t.isDeleted.equals(false))).get();
    expect(all.length, 2);
    final original = all.firstWhere((t) => t.id == id);
    final spawned = all.firstWhere((t) => t.id != id);
    expect(original.status, TaskStatus.done);
    expect(original.completedAt, isNotNull);
    expect(spawned.status, TaskStatus.todo);
    expect(spawned.dueAt, DateTime(2026, 6, 21, 9));
    expect(spawned.recurrence, Recurrence.daily);
    await db.close();
  });

  test('Ink stroke points survive a JSON round-trip', () {
    final stroke = Stroke(
      points: const [
        PointVector(1, 2, 0.5),
        PointVector(3, 4, 0.8),
      ],
      color: const Color(0xFF000000),
      width: 5,
    );
    final restored = Stroke.pointsFromJson(stroke.pointsToJson());
    expect(restored.length, 2);
    expect(restored.first.x, 1);
    expect(restored.first.y, 2);
    expect(restored.first.pressure, 0.5);
    expect(restored.last.pressure, 0.8);
  });
}
