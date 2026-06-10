import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'local/database.dart';
import 'repositories/link_repository.dart';
import 'repositories/note_repository.dart';
import 'repositories/task_repository.dart';

/// Single app-wide Drift database instance.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(ref.watch(databaseProvider), ref.watch(uuidProvider));
});

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepository(ref.watch(databaseProvider), ref.watch(uuidProvider));
});

final linkRepositoryProvider = Provider<LinkRepository>((ref) {
  return LinkRepository(ref.watch(databaseProvider), ref.watch(uuidProvider));
});
