import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'local/database.dart';
import 'remote/supabase_config.dart';
import 'remote/sync_service.dart';
import 'repositories/link_repository.dart';
import 'repositories/note_repository.dart';
import 'repositories/subtask_repository.dart';
import 'repositories/task_repository.dart';

/// Single app-wide Drift database instance.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!SupabaseConfig.isConfigured) return null;
  return Supabase.instance.client;
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    ref.watch(databaseProvider),
    ref.watch(supabaseClientProvider),
  );
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(
    ref.watch(databaseProvider),
    ref.watch(uuidProvider),
    ref.watch(syncServiceProvider),
  );
});

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepository(
    ref.watch(databaseProvider),
    ref.watch(uuidProvider),
    ref.watch(syncServiceProvider),
  );
});

final linkRepositoryProvider = Provider<LinkRepository>((ref) {
  return LinkRepository(
    ref.watch(databaseProvider),
    ref.watch(uuidProvider),
    ref.watch(syncServiceProvider),
  );
});

final subtaskRepositoryProvider = Provider<SubtaskRepository>((ref) {
  return SubtaskRepository(
    ref.watch(databaseProvider),
    ref.watch(uuidProvider),
    ref.watch(syncServiceProvider),
  );
});
