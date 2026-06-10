import 'package:flutter/material.dart';

import '../../core/enums.dart';
import '../../data/local/database.dart';
import 'ink/ink_canvas_screen.dart';
import 'text_note_editor.dart';

/// Opens the correct editor for [note] based on its type.
void openNote(BuildContext context, NoteRow note) {
  if (note.type == NoteType.ink) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InkCanvasScreen(noteId: note.id, title: note.title),
      ),
    );
  } else {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TextNoteEditor(noteId: note.id),
      ),
    );
  }
}
