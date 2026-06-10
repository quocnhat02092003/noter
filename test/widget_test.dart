// Smoke + unit tests for Noter.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noter/app/home_shell.dart';
import 'package:noter/core/enums.dart';
import 'package:noter/data/local/database.dart';
import 'package:noter/features/notes/ink/ink_models.dart';
import 'package:noter/features/notes/note_providers.dart';
import 'package:noter/features/tasks/task_providers.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('vi'));

  testWidgets('App shell renders the three bottom-nav tabs',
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
  });

  test('TaskContext exposes a label for each value', () {
    for (final c in TaskContext.values) {
      expect(c.label, isNotEmpty);
    }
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
