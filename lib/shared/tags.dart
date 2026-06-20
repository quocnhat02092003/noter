/// Tags are stored as a single comma-separated column on tasks/notes to keep
/// the schema simple and offline-friendly. These helpers parse and encode them.
library;

List<String> parseTags(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  return raw
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList(growable: false);
}

String? encodeTags(Iterable<String> tags) {
  final cleaned = tags
      .map((t) => t.trim().replaceAll(',', ' '))
      .where((t) => t.isNotEmpty)
      .toSet()
      .toList();
  if (cleaned.isEmpty) return null;
  return cleaned.join(', ');
}
