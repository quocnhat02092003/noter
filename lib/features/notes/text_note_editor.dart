import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/database.dart';
import '../../data/providers.dart';
import 'widgets/note_links_sheet.dart';

/// Rich-text note editor backed by flutter_quill.
///
/// Storage is backward compatible: [NoteRow.contentText] holds a Quill delta
/// JSON for notes created here, but plain text from older notes still loads.
/// A plain-text mirror is written to [NoteRow.contentPreview] for list previews
/// and search.
class TextNoteEditor extends ConsumerStatefulWidget {
  const TextNoteEditor({super.key, required this.noteId});

  final String noteId;

  @override
  ConsumerState<TextNoteEditor> createState() => _TextNoteEditorState();
}

class _TextNoteEditorState extends ConsumerState<TextNoteEditor> {
  final _titleCtrl = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollCtrl = ScrollController();
  QuillController? _quill;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final note = await ref.read(noteRepositoryProvider).getById(widget.noteId);
    if (!mounted) return;
    _titleCtrl.text = note?.title ?? '';
    _quill = QuillController(
      document: _documentFrom(note?.contentText),
      selection: const TextSelection.collapsed(offset: 0),
    );
    setState(() => _loaded = true);
  }

  /// Parse stored content into a Quill [Document], tolerating legacy plain text.
  Document _documentFrom(String? raw) {
    if (raw == null || raw.trim().isEmpty) return Document();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return Document.fromJson(decoded);
    } catch (_) {
      // Not JSON — fall through to plain-text handling.
    }
    final doc = Document()..insert(0, raw);
    return doc;
  }

  Future<void> _save() async {
    final quill = _quill;
    if (quill == null) return;
    final delta = jsonEncode(quill.document.toDelta().toJson());
    final preview = quill.document.toPlainText().trim();
    await ref
        .read(noteRepositoryProvider)
        .update(
          widget.noteId,
          title: _titleCtrl.text.trim(),
          contentText: delta,
          contentPreview: preview,
        );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _focusNode.dispose();
    _scrollCtrl.dispose();
    _quill?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quill = _quill;
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ghi chú'),
          actions: [
            IconButton(
              tooltip: 'Công việc liên kết',
              onPressed: () => showNoteLinksSheet(context, ref, widget.noteId),
              icon: const Icon(Icons.link_rounded),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () async {
                  await _save();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã lưu'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Lưu'),
              ),
            ),
          ],
        ),
        body: !_loaded || quill == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: TextField(
                      controller: _titleCtrl,
                      style: Theme.of(context).textTheme.titleLarge,
                      decoration: const InputDecoration(
                        hintText: 'Tiêu đề',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  QuillSimpleToolbar(
                    controller: quill,
                    config: const QuillSimpleToolbarConfig(
                      showFontFamily: false,
                      showFontSize: false,
                      showSearchButton: false,
                      multiRowsDisplay: false,
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: QuillEditor.basic(
                      controller: quill,
                      focusNode: _focusNode,
                      scrollController: _scrollCtrl,
                      config: const QuillEditorConfig(
                        placeholder: 'Bắt đầu viết...',
                        padding: EdgeInsets.all(16),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Helper to navigate to the editor for a given note.
void openTextNote(BuildContext context, NoteRow note) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => TextNoteEditor(noteId: note.id)),
  );
}
