import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/design.dart';
import '../../shared/empty_state.dart';
import 'note_navigation.dart';
import 'note_providers.dart';

/// Search across note titles, plain-text content and OCR'd handwriting.
class NoteSearchScreen extends ConsumerStatefulWidget {
  const NoteSearchScreen({super.key});

  @override
  ConsumerState<NoteSearchScreen> createState() => _NoteSearchScreenState();
}

class _NoteSearchScreenState extends ConsumerState<NoteSearchScreen> {
  final _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Reset the query when the screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(noteSearchQueryProvider.notifier).state = '';
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = ref.watch(noteSearchQueryProvider);
    final results = ref.watch(noteSearchResultsProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: Insets.lg),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tìm trong ghi chú & chữ viết tay...',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _ctrl.clear();
                        ref.read(noteSearchQueryProvider.notifier).state = '';
                      },
                    ),
            ),
            onChanged: (v) =>
                ref.read(noteSearchQueryProvider.notifier).state = v,
          ),
        ),
      ),
      body: results.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (list) {
          if (query.isEmpty) {
            return const EmptyState(
              icon: Icons.search_rounded,
              title: 'Nhập từ khoá',
              message:
                  'Tìm theo tiêu đề, nội dung, hoặc chữ viết tay đã nhận diện.',
            );
          }
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Không tìm thấy',
              message: 'Thử từ khoá khác.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: Insets.gutter,
              vertical: Insets.md,
            ),
            itemCount: list.length,
            separatorBuilder: (_, _) => const Gap(Insets.sm),
            itemBuilder: (_, i) {
              final note = list[i];
              final accent = note.context.color;
              final preview = (note.contentPreview ?? note.ocrText ?? '')
                  .trim();
              return Material(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: Radii.brMd,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: Radii.brSm,
                    ),
                    child: Icon(note.type.icon, color: accent, size: 20),
                  ),
                  title: Text(
                    note.title.trim().isEmpty ? 'Không tiêu đề' : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: preview.isEmpty
                      ? Text(note.type.label)
                      : Text(
                          preview.replaceAll('\n', ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  onTap: () => openNote(context, note),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
