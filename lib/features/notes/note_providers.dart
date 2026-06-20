import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/database.dart';
import '../../data/providers.dart';

/// All non-deleted notes, newest first.
final notesProvider = StreamProvider<List<NoteRow>>((ref) {
  return ref.watch(noteRepositoryProvider).watchNotes();
});

/// Ink strokes for a single note, keyed by note id.
final strokesProvider = StreamProvider.family<List<InkStrokeRow>, String>((
  ref,
  noteId,
) {
  return ref.watch(noteRepositoryProvider).watchStrokes(noteId);
});

/// A single note (reactive), keyed by note id.
final noteByIdProvider = StreamProvider.family<NoteRow?, String>((ref, noteId) {
  return ref.watch(noteRepositoryProvider).watchNote(noteId);
});

/// Current note search query.
final noteSearchQueryProvider = StateProvider<String>((ref) => '');

/// Notes matching [noteSearchQueryProvider] (title + preview + OCR text).
final noteSearchResultsProvider = StreamProvider<List<NoteRow>>((ref) {
  final query = ref.watch(noteSearchQueryProvider);
  return ref.watch(noteRepositoryProvider).searchNotes(query);
});

/// Tasks linked to a note (backlinks), keyed by note id.
final tasksForNoteProvider = StreamProvider.family<List<TaskRow>, String>((
  ref,
  noteId,
) {
  return ref.watch(linkRepositoryProvider).watchTasksForNote(noteId);
});

/// Notes linked to a task, keyed by task id.
final notesForTaskProvider = StreamProvider.family<List<NoteRow>, String>((
  ref,
  taskId,
) {
  return ref.watch(linkRepositoryProvider).watchNotesForTask(taskId);
});
