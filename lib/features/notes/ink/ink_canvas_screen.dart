import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perfect_freehand/perfect_freehand.dart';

import '../../../core/enums.dart';
import '../../../data/local/database.dart';
import '../../../data/providers.dart';
import '../note_providers.dart';
import '../widgets/note_links_sheet.dart';
import 'handwriting_recognizer.dart';
import 'ink_models.dart';
import 'ink_painter.dart';
import 'ink_toolbar.dart';

/// Size of the (practically infinite) drawing surface in scene coordinates.
const double _kCanvasSize = 6000;

enum _Mode { draw, erase, pan }

/// A reversible drawing action, used to power undo/redo within a session.
class _InkAction {
  _InkAction.add(this.id) : isAdd = true;
  _InkAction.erase(this.id) : isAdd = false;

  final String id;
  final bool isAdd;
}

/// Live stroke holder. Mutating its points and calling [bump] repaints only the
/// active-ink layer — no widget rebuild — which is the key to smooth inking.
class _ActiveStroke extends ChangeNotifier {
  Stroke? stroke;

  void start(Stroke s) {
    stroke = s;
    notifyListeners();
  }

  void bump() => notifyListeners();

  void clear() {
    stroke = null;
    notifyListeners();
  }
}

class _Committed {
  _Committed(this.id, this.stroke);
  final String id;
  final Stroke stroke;
}

class InkCanvasScreen extends ConsumerStatefulWidget {
  const InkCanvasScreen({super.key, required this.noteId, this.title});

  final String noteId;
  final String? title;

  @override
  ConsumerState<InkCanvasScreen> createState() => _InkCanvasScreenState();
}

class _InkCanvasScreenState extends ConsumerState<InkCanvasScreen> {
  final TransformationController _tc = TransformationController();
  final _ActiveStroke _active = _ActiveStroke();

  // Tool state.
  Color _color = const Color(0xFF1A1A1A);
  double _width = 5;
  InkTool _inkTool = InkTool.pen;
  _Mode _mode = _Mode.draw;

  // Per-session pen presets and recently used custom colors.
  final List<PenPreset> _presets = List.of(kDefaultPresets);
  final List<Color> _recentColors = [];

  // Undo / redo history (this session).
  final List<_InkAction> _undo = [];
  final List<_InkAction> _redo = [];

  // Palm rejection.
  bool _manualStylusOnly = false;
  bool _stylusSeen = false;

  // Pointer bookkeeping so stylus-draw and finger-pan can coexist.
  int? _drawPointer;
  int? _panPointer;
  Offset _panLast = Offset.zero;
  final Set<String> _erasedThisGesture = {};

  // Cache: parse each committed stroke's points once, reuse across rebuilds.
  final Map<String, Stroke> _cache = {};
  List<_Committed> _committed = const [];

  bool get _palmRejectActive => _manualStylusOnly || _stylusSeen;

  @override
  void dispose() {
    _tc.dispose();
    _active.dispose();
    super.dispose();
  }

  double _pressure(PointerEvent e) {
    final range = e.pressureMax - e.pressureMin;
    if (range <= 0) return e.pressure.clamp(0.0, 1.0);
    return ((e.pressure - e.pressureMin) / range).clamp(0.0, 1.0);
  }

  bool _isDrawPointer(PointerEvent e) {
    switch (e.kind) {
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
      case PointerDeviceKind.mouse:
        return true;
      default:
        return !_palmRejectActive;
    }
  }

  // ---- Pointer handling ----

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.stylus && !_stylusSeen) {
      setState(() => _stylusSeen = true);
    }
    final draws = _isDrawPointer(e);
    if (draws && _drawPointer == null) {
      _drawPointer = e.pointer;
      final scene = _tc.toScene(e.localPosition);
      if (_mode == _Mode.erase) {
        _erasedThisGesture.clear();
        _eraseAt(scene);
      } else {
        _active.start(
          Stroke(
            points: [PointVector(scene.dx, scene.dy, _pressure(e))],
            color: _color,
            width: _width,
            tool: _inkTool,
          ),
        );
      }
    } else if (!draws && _panPointer == null) {
      _panPointer = e.pointer;
      _panLast = e.localPosition;
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer == _drawPointer) {
      final scene = _tc.toScene(e.localPosition);
      if (_mode == _Mode.erase) {
        _eraseAt(scene);
      } else {
        final s = _active.stroke;
        if (s == null) return;
        s.points.add(PointVector(scene.dx, scene.dy, _pressure(e)));
        _active.bump();
      }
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
    if (_mode == _Mode.erase) {
      _erasedThisGesture.clear();
      return;
    }
    final s = _active.stroke;
    if (s != null && s.points.length > 1) {
      final id = await ref
          .read(noteRepositoryProvider)
          .addStroke(
            noteId: widget.noteId,
            pointsJson: s.pointsToJson(),
            color: s.color.toARGB32(),
            strokeWidth: s.width,
            tool: s.tool,
          );
      _undo.add(_InkAction.add(id));
      _redo.clear();
    }
    _active.clear();
  }

  void _eraseAt(Offset scene) {
    final radius = (_width * 2).clamp(14.0, 40.0);
    for (final c in _committed) {
      if (_erasedThisGesture.contains(c.id)) continue;
      if (c.stroke.hitTest(scene, radius)) {
        _erasedThisGesture.add(c.id);
        ref
            .read(noteRepositoryProvider)
            .softDeleteStroke(c.id, widget.noteId);
        _undo.add(_InkAction.erase(c.id));
        _redo.clear();
      }
    }
  }

  // ---- Undo / redo ----

  Future<void> _doUndo() async {
    final repo = ref.read(noteRepositoryProvider);
    if (_undo.isEmpty) {
      // Fallback: drop the most recent stroke even from a prior session.
      final last = await repo.latestStroke(widget.noteId);
      if (last != null) await repo.softDeleteStroke(last.id, widget.noteId);
      return;
    }
    final action = _undo.removeLast();
    if (action.isAdd) {
      await repo.softDeleteStroke(action.id, widget.noteId);
    } else {
      await repo.restoreStroke(action.id, widget.noteId);
    }
    _redo.add(action);
    setState(() {});
  }

  Future<void> _doRedo() async {
    if (_redo.isEmpty) return;
    final repo = ref.read(noteRepositoryProvider);
    final action = _redo.removeLast();
    if (action.isAdd) {
      await repo.restoreStroke(action.id, widget.noteId);
    } else {
      await repo.softDeleteStroke(action.id, widget.noteId);
    }
    _undo.add(action);
    setState(() {});
  }

  // ---- Misc actions ----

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

  Stroke _strokeFor(InkStrokeRow r) {
    final cached = _cache[r.id];
    if (cached != null) return cached;
    final s = Stroke(
      points: Stroke.pointsFromJson(r.pointsJson),
      color: Color(r.color),
      width: r.strokeWidth,
      tool: r.tool,
    );
    _cache[r.id] = s;
    return s;
  }

  Future<void> _recognize() async {
    final rows = ref.read(strokesProvider(widget.noteId)).valueOrNull ?? [];
    if (rows.isEmpty) {
      _snack('Chưa có nét vẽ để nhận diện');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Đang nhận diện chữ...'),
        duration: Duration(seconds: 1),
      ),
    );
    final strokes = rows.map(_strokeFor).toList();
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xoá toàn bộ nét vẽ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _undo.clear();
      _redo.clear();
      await ref.read(noteRepositoryProvider).clearStrokes(widget.noteId);
    }
  }

  Future<void> _pickColor() async {
    final picked = await showColorPicker(context, _color);
    if (picked == null) return;
    setState(() {
      _color = picked;
      _recentColors.removeWhere((c) => c.toARGB32() == picked.toARGB32());
      _recentColors.insert(0, picked);
      if (_recentColors.length > 6) _recentColors.removeLast();
    });
  }

  void _applyPreset(PenPreset p) {
    setState(() {
      _color = p.color;
      _width = p.width;
      _inkTool = p.tool;
      _mode = _Mode.draw;
    });
  }

  void _saveCurrentPreset() {
    final preset = PenPreset(tool: _inkTool, color: _color, width: _width);
    if (_presets.any((p) => p == preset)) return;
    setState(() => _presets.add(preset));
    _snack('Đã lưu bút');
  }

  @override
  Widget build(BuildContext context) {
    final strokesAsync = ref.watch(strokesProvider(widget.noteId));
    final note = ref.watch(noteByIdProvider(widget.noteId)).valueOrNull;
    final paper = note?.paperStyle ?? PaperStyle.plain;
    final theme = Theme.of(context);
    final interacting = _mode == _Mode.draw || _mode == _Mode.erase;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title?.isNotEmpty == true ? widget.title! : 'Vẽ tay',
        ),
        actions: [
          IconButton(
            tooltip: 'Hoàn tác',
            onPressed: _doUndo,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Làm lại',
            onPressed: _redo.isEmpty ? null : _doRedo,
            icon: const Icon(Icons.redo_rounded),
          ),
          PopupMenuButton<PaperStyle>(
            tooltip: 'Nền giấy',
            icon: const Icon(Icons.dashboard_outlined),
            initialValue: paper,
            onSelected: (s) =>
                ref.read(noteRepositoryProvider).setPaperStyle(widget.noteId, s),
            itemBuilder: (_) => [
              for (final s in PaperStyle.values)
                PopupMenuItem(
                  value: s,
                  child: Row(
                    children: [
                      Icon(s.icon, size: 20),
                      const SizedBox(width: 12),
                      Text(s.label),
                    ],
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'recognize':
                  _recognize();
                case 'links':
                  showNoteLinksSheet(context, ref, widget.noteId);
                case 'clear':
                  _confirmClear();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'recognize',
                child: ListTile(
                  leading: Icon(Icons.text_fields_rounded),
                  title: Text('Nhận diện chữ'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'links',
                child: ListTile(
                  leading: Icon(Icons.link_rounded),
                  title: Text('Công việc liên kết'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'clear',
                child: ListTile(
                  leading: Icon(Icons.delete_outline_rounded),
                  title: Text('Xoá hết'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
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
                // Refresh the committed cache (cheap: parses only new ids).
                final liveIds = rows.map((r) => r.id).toSet();
                _cache.removeWhere((id, _) => !liveIds.contains(id));
                _committed = rows
                    .map((r) => _Committed(r.id, _strokeFor(r)))
                    .toList(growable: false);
                final strokes = _committed
                    .map((c) => c.stroke)
                    .toList(growable: false);

                final gridColor = theme.colorScheme.outlineVariant.withValues(
                  alpha: 0.6,
                );

                return Stack(
                  children: [
                    InteractiveViewer(
                      transformationController: _tc,
                      panEnabled: !interacting,
                      scaleEnabled: !interacting,
                      constrained: false,
                      minScale: 0.2,
                      maxScale: 6,
                      boundaryMargin: const EdgeInsets.all(double.infinity),
                      child: SizedBox(
                        width: _kCanvasSize,
                        height: _kCanvasSize,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: PaperPainter(
                                    style: paper,
                                    lineColor: gridColor,
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: CommittedInkPainter(strokes),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: ActiveInkPainter(
                                    listenable: _active,
                                    current: () => _active.stroke,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (interacting)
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
                            onTap: () => _zoom(1.25),
                          ),
                          const SizedBox(height: 8),
                          _RoundBtn(
                            icon: Icons.remove_rounded,
                            onTap: () => _zoom(0.8),
                          ),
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
          InkToolbar(
            mode: _toolbarMode,
            onModeChanged: _onToolbarMode,
            palmReject: _palmRejectActive,
            onTogglePalm: () =>
                setState(() => _manualStylusOnly = !_manualStylusOnly),
            color: _color,
            width: _width,
            onColor: (c) => setState(() => _color = c),
            onWidth: (w) => setState(() => _width = w),
            onPickColor: _pickColor,
            recentColors: _recentColors,
            presets: _presets,
            onApplyPreset: _applyPreset,
            onSavePreset: _saveCurrentPreset,
            background: theme.colorScheme.surfaceContainerHighest,
          ),
        ],
      ),
    );
  }

  // Bridge between the screen's (_mode + _inkTool) and the toolbar's flat enum.
  ToolbarMode get _toolbarMode {
    if (_mode == _Mode.pan) return ToolbarMode.pan;
    if (_mode == _Mode.erase) return ToolbarMode.eraser;
    switch (_inkTool) {
      case InkTool.pen:
        return ToolbarMode.pen;
      case InkTool.highlighter:
        return ToolbarMode.highlighter;
      case InkTool.pencil:
        return ToolbarMode.pencil;
    }
  }

  void _onToolbarMode(ToolbarMode m) {
    setState(() {
      switch (m) {
        case ToolbarMode.pen:
          _mode = _Mode.draw;
          _inkTool = InkTool.pen;
        case ToolbarMode.highlighter:
          _mode = _Mode.draw;
          _inkTool = InkTool.highlighter;
        case ToolbarMode.pencil:
          _mode = _Mode.draw;
          _inkTool = InkTool.pencil;
        case ToolbarMode.eraser:
          _mode = _Mode.erase;
        case ToolbarMode.pan:
          _mode = _Mode.pan;
      }
    });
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
