import 'package:flutter/material.dart';

import '../../../core/enums.dart';

/// Flat selection model for the toolbar: the active instrument *or* a mode.
enum ToolbarMode { pen, highlighter, pencil, eraser, pan }

extension on ToolbarMode {
  IconData get icon {
    switch (this) {
      case ToolbarMode.pen:
        return Icons.edit_rounded;
      case ToolbarMode.highlighter:
        return Icons.brush_rounded;
      case ToolbarMode.pencil:
        return Icons.create_outlined;
      case ToolbarMode.eraser:
        return Icons.cleaning_services_rounded;
      case ToolbarMode.pan:
        return Icons.pan_tool_alt_rounded;
    }
  }

  String get label {
    switch (this) {
      case ToolbarMode.pen:
        return 'Bút';
      case ToolbarMode.highlighter:
        return 'Highlight';
      case ToolbarMode.pencil:
        return 'Chì';
      case ToolbarMode.eraser:
        return 'Tẩy';
      case ToolbarMode.pan:
        return 'Kéo';
    }
  }
}

/// A saved pen: instrument + colour + width, applied with one tap.
class PenPreset {
  const PenPreset({required this.tool, required this.color, required this.width});

  final InkTool tool;
  final Color color;
  final double width;

  @override
  bool operator ==(Object other) =>
      other is PenPreset &&
      other.tool == tool &&
      other.color.toARGB32() == color.toARGB32() &&
      other.width == width;

  @override
  int get hashCode => Object.hash(tool, color.toARGB32(), width);
}

const List<PenPreset> kDefaultPresets = [
  PenPreset(tool: InkTool.pen, color: Color(0xFF1A1A1A), width: 4),
  PenPreset(tool: InkTool.pen, color: Color(0xFFC62828), width: 3),
  PenPreset(tool: InkTool.highlighter, color: Color(0xFFFFEB3B), width: 6),
  PenPreset(tool: InkTool.pencil, color: Color(0xFF607D8B), width: 3),
];

/// The bottom drawing toolbar: tool row, pen presets, colour swatches + custom
/// colour, and the width slider.
class InkToolbar extends StatelessWidget {
  const InkToolbar({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.palmReject,
    required this.onTogglePalm,
    required this.color,
    required this.width,
    required this.onColor,
    required this.onWidth,
    required this.onPickColor,
    required this.recentColors,
    required this.presets,
    required this.onApplyPreset,
    required this.onSavePreset,
    required this.background,
  });

  final ToolbarMode mode;
  final ValueChanged<ToolbarMode> onModeChanged;
  final bool palmReject;
  final VoidCallback onTogglePalm;
  final Color color;
  final double width;
  final ValueChanged<Color> onColor;
  final ValueChanged<double> onWidth;
  final VoidCallback onPickColor;
  final List<Color> recentColors;
  final List<PenPreset> presets;
  final ValueChanged<PenPreset> onApplyPreset;
  final VoidCallback onSavePreset;
  final Color background;

  static const _palette = [
    Color(0xFF1A1A1A),
    Color(0xFFC62828),
    Color(0xFF1565C0),
    Color(0xFF2E7D32),
    Color(0xFFEF6C00),
    Color(0xFF6A1B9A),
    Color(0xFFFFEB3B),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final swatches = <Color>[
      ..._palette,
      ...recentColors.where(
        (c) => !_palette.any((p) => p.toARGB32() == c.toARGB32()),
      ),
    ];

    return SafeArea(
      top: false,
      child: Container(
        color: background,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Tool row.
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final m in ToolbarMode.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _ToolChip(
                              icon: m.icon,
                              label: m.label,
                              selected: mode == m,
                              onTap: () => onModeChanged(m),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  isSelected: palmReject,
                  tooltip: 'Chỉ dùng bút (chống tì tay)',
                  onPressed: onTogglePalm,
                  icon: Icon(
                    palmReject ? Icons.draw : Icons.front_hand_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Pen presets.
            SizedBox(
              height: 34,
              child: Row(
                children: [
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: presets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final p = presets[i];
                        return ActionChip(
                          avatar: Icon(p.tool.icon, size: 16, color: p.color),
                          label: Text(p.width.toStringAsFixed(0)),
                          onPressed: () => onApplyPreset(p),
                        );
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Lưu bút hiện tại',
                    visualDensity: VisualDensity.compact,
                    onPressed: onSavePreset,
                    icon: const Icon(Icons.bookmark_add_outlined),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // Colours + width.
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final c in swatches)
                          _Swatch(
                            color: c,
                            selected: c.toARGB32() == color.toARGB32(),
                            onTap: () => onColor(c),
                          ),
                        // Custom colour button.
                        GestureDetector(
                          onTap: onPickColor,
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              gradient: const SweepGradient(
                                colors: [
                                  Colors.red,
                                  Colors.yellow,
                                  Colors.green,
                                  Colors.cyan,
                                  Colors.blue,
                                  Colors.purple,
                                  Colors.red,
                                ],
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            child: const Icon(Icons.add, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.line_weight_rounded, size: 18),
                Expanded(
                  child: Slider(
                    min: 1,
                    max: 20,
                    value: width,
                    label: width.toStringAsFixed(0),
                    onChanged: onWidth,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurfaceVariant;
    return Material(
      color: selected
          ? theme.colorScheme.primary
          : theme.colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Colors.black12,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

/// A lightweight RGB colour picker (no external dependency). Returns the chosen
/// colour, or null if cancelled.
Future<Color?> showColorPicker(BuildContext context, Color initial) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _ColorPickerDialog(initial: initial),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    return AlertDialog(
      title: const Text('Chọn màu'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
          ),
          const SizedBox(height: 16),
          _channel('Màu sắc', _hsv.hue, 0, 360, Colors.red, (v) {
            setState(() => _hsv = _hsv.withHue(v));
          }),
          _channel('Độ đậm', _hsv.saturation, 0, 1, color, (v) {
            setState(() => _hsv = _hsv.withSaturation(v));
          }),
          _channel('Độ sáng', _hsv.value, 0, 1, color, (v) {
            setState(() => _hsv = _hsv.withValue(v));
          }),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, color),
          child: const Text('Chọn'),
        ),
      ],
    );
  }

  Widget _channel(
    String label,
    double value,
    double min,
    double max,
    Color accent,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
        Expanded(
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            activeColor: accent,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
