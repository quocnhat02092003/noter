import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perfect_freehand/perfect_freehand.dart';

import '../../../data/local/database.dart';
import '../../../data/providers.dart';
import '../note_providers.dart';
import '../widgets/note_links_sheet.dart';
import 'handwriting_recognizer.dart';
import 'ink_models.dart';
import 'ink_painter.dart';

/// Size of the (practically infinite) drawing surface in scene coordinates.
const double _kCanvasSize = 6000;

enum _Tool { draw, pan }

class InkCanvasScreen extends ConsumerStatefulWidget {
  const InkCanvasScreen({super.key, required this.noteId, this.title});

  final String noteId;
  final String? title;

  @override
  ConsumerState<InkCanvasScreen> createState() => _InkCanvasScreenState();
}

class _InkCanvasScreenState extends ConsumerState<InkCanvasScreen> {
  final TransformationController _tc = TransformationController();

  Stroke? _current;
  Color _color = const Color(0xFF1A1A1A);
  double _width = 5;
  _Tool _tool = _Tool.draw;

  /// Manual palm-rejection toggle. Auto-enabled once a stylus is detected.
  bool _manualStylusOnly = false;
  bool _stylusSeen = false;

  // Active pointer bookkeeping so stylus-draw and finger-pan can coexist.
  int? _drawPointer;
  int? _panPointer;
  Offset _panLast = Offset.zero;

  bool get _palmRejectActive => _manualStylusOnly || _stylusSeen;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  /// Whether [event] should draw (vs pan). Stylus and mouse always draw; touch
  /// draws only when palm rejection is off (otherwise it pans the canvas).
  bool _isDrawPointer(PointerEvent event) {
    switch (event.kind) {
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
        return true;
      case PointerDeviceKind.mouse:
        return true;
      default:
        return !_palmRejectActive;
    }
  }

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.stylus && !_stylusSeen) {
      setState(() => _stylusSeen = true);
    }
    if (_isDrawPointer(e) && _drawPointer == null) {
      _drawPointer = e.pointer;
      final scene = _tc.toScene(e.localPosition);
      setState(() {
        _current = Stroke(
          points: [PointVector(scene.dx, scene.dy, e.pressure)],
          color: _color,
          width: _width,
        );
      });
    } else if (!_isDrawPointer(e) && _panPointer == null) {
      _panPointer = e.pointer;
      _panLast = e.localPosition;
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer == _drawPointer) {
      final current = _current;
      if (current == null) return;
      final scene = _tc.toScene(e.localPosition);
      setState(() {
        current.points.add(PointVector(scene.dx, scene.dy, e.pressure));
      });
    } else if (e.pointer == _panPointer) {
      final delta = e.localPosition - _panLast;
      _panLast = e.localPosition;
      final m = _tc.value.clone();
      m.storage[12] += delta.dx;
      m.storage[13] += delta.dy;
      _tc.value = m;
    }
  }

  Future<void> _onUp(PointerEvent e) async {
    if (e.pointer == _panPointer) {
      _panPointer = null;
      return;
    }
    if (e.pointer != _drawPointer) return;
    _drawPointer = null;
    final current = _current;
    if (current != null && current.points.length > 1) {
      await ref.read(noteRepositoryProvider).addStroke(
            noteId: widget.noteId,
            pointsJson: current.pointsToJson(),
            color: current.color.toARGB32(),
            strokeWidth: current.width,
          );
    }
    if (mounted) setState(() => _current = null);
  }

  void _zoom(double factor) {
    final size = context.size;
    if (size == null) return;
    final center = Offset(size.width / 2, size.height / 2);
    final scene = _tc.toScene(center);
    final m = _tc.value.clone()
      ..translateByDouble(scene.dx, scene.dy, 0, 1)
      ..scaleByDouble(factor, factor, factor, 1)
      ..translateByDouble(-scene.dx, -scene.dy, 0, 1);
    _tc.value = m;
  }

  Stroke _fromRow(InkStrokeRow r) => Stroke(
        points: Stroke.pointsFromJson(r.pointsJson),
        color: Color(r.color),
        width: r.strokeWidth,
      );

  Future<void> _recognize() async {
    final rows = ref.read(strokesProvider(widget.noteId)).valueOrNull ?? [];
    if (rows.isEmpty) {
      _snack('Chưa có nét vẽ để nhận diện');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(
      content: Text('Đang nhận diện chữ...'),
      duration: Duration(seconds: 1),
    ));
    final strokes = rows.map(_fromRow).toList();
    final result = await HandwritingRecognizer().recognize(strokes);
    if (!mounted) return;
    if (!result.supported) {
      _snack('Nhận diện chữ viết tay chỉ chạy trên Android/iOS');
      return;
    }
    if (!result.isSuccess) {
      _snack('Lỗi nhận diện: ${result.error}');
      return;
    }
    final text = (result.text ?? '').trim();
    await ref.read(noteRepositoryProvider).updateOcrText(widget.noteId, text);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Chữ đã nhận diện'),
        content: Text(text.isEmpty ? '(không có chữ)' : text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xoá toàn bộ nét vẽ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xoá')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(noteRepositoryProvider).clearStrokes(widget.noteId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strokesAsync = ref.watch(strokesProvider(widget.noteId));
    final theme = Theme.of(context);
    final drawing = _tool == _Tool.draw;

    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.title?.isNotEmpty == true ? widget.title! : 'Vẽ tay'),
        actions: [
          IconButton(
            tooltip: 'Nhận diện chữ viết tay',
            onPressed: _recognize,
            icon: const Icon(Icons.text_fields_rounded),
          ),
          IconButton(
            tooltip: 'Công việc liên kết',
            onPressed: () =>
                showNoteLinksSheet(context, ref, widget.noteId),
            icon: const Icon(Icons.link_rounded),
          ),
          IconButton(
            tooltip: 'Hoàn tác',
            onPressed: () => ref
                .read(noteRepositoryProvider)
                .removeLastStroke(widget.noteId),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Xoá hết',
            onPressed: _confirmClear,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_palmRejectActive)
            Container(
              width: double.infinity,
              color: theme.colorScheme.secondaryContainer,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
              child: Text(
                _stylusSeen
                    ? 'Đã nhận diện bút — chạm tay để kéo, tì tay được bỏ qua'
                    : 'Chế độ chỉ dùng bút đang BẬT',
                style: theme.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
            ),
          Expanded(
            child: strokesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Lỗi: $e')),
              data: (rows) {
                final committed = rows.map(_fromRow).toList();
                return Stack(
                  children: [
                    InteractiveViewer(
                      transformationController: _tc,
                      panEnabled: !drawing,
                      scaleEnabled: !drawing,
                      constrained: false,
                      minScale: 0.2,
                      maxScale: 6,
                      boundaryMargin: const EdgeInsets.all(double.infinity),
                      child: SizedBox(
                        width: _kCanvasSize,
                        height: _kCanvasSize,
                        child: CustomPaint(
                          painter: InkPainter(
                            strokes: committed,
                            current: _current,
                          ),
                          size: const Size(_kCanvasSize, _kCanvasSize),
                        ),
                      ),
                    ),
                    if (drawing)
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: _onDown,
                          onPointerMove: _onMove,
                          onPointerUp: _onUp,
                          onPointerCancel: _onUp,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Column(
                        children: [
                          _RoundBtn(
                              icon: Icons.add_rounded,
                              onTap: () => _zoom(1.25)),
                          const SizedBox(height: 8),
                          _RoundBtn(
                              icon: Icons.remove_rounded,
                              onTap: () => _zoom(0.8)),
                          const SizedBox(height: 8),
                          _RoundBtn(
                            icon: Icons.center_focus_strong_rounded,
                            onTap: () => _tc.value = Matrix4.identity(),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          _Toolbar(
            tool: _tool,
            onTool: (t) => setState(() => _tool = t),
            palmReject: _palmRejectActive,
            onTogglePalm: () =>
                setState(() => _manualStylusOnly = !_manualStylusOnly),
            color: _color,
            width: _width,
            onColor: (c) => setState(() => _color = c),
            onWidth: (w) => setState(() => _width = w),
            background: theme.colorScheme.surfaceContainerHighest,
          ),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon)),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.tool,
    required this.onTool,
    required this.palmReject,
    required this.onTogglePalm,
    required this.color,
    required this.width,
    required this.onColor,
    required this.onWidth,
    required this.background,
  });

  final _Tool tool;
  final ValueChanged<_Tool> onTool;
  final bool palmReject;
  final VoidCallback onTogglePalm;
  final Color color;
  final double width;
  final ValueChanged<Color> onColor;
  final ValueChanged<double> onWidth;
  final Color background;

  static const _palette = [
    Color(0xFF1A1A1A),
    Color(0xFFC62828),
    Color(0xFF1565C0),
    Color(0xFF2E7D32),
    Color(0xFFEF6C00),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        color: background,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SegmentedButton<_Tool>(
                  segments: const [
                    ButtonSegment(
                      value: _Tool.draw,
                      icon: Icon(Icons.edit),
                      label: Text('Vẽ'),
                    ),
                    ButtonSegment(
                      value: _Tool.pan,
                      icon: Icon(Icons.pan_tool_alt),
                      label: Text('Kéo'),
                    ),
                  ],
                  selected: {tool},
                  onSelectionChanged: (s) => onTool(s.first),
                ),
                const Spacer(),
                IconButton.filledTonal(
                  isSelected: palmReject,
                  tooltip: 'Chỉ dùng bút (chống tì tay)',
                  onPressed: onTogglePalm,
                  icon: Icon(palmReject ? Icons.draw : Icons.front_hand_outlined),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final c in _palette)
                  GestureDetector(
                    onTap: () => onColor(c),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c == color
                              ? Theme.of(context).colorScheme.primary
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    min: 1,
                    max: 18,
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
