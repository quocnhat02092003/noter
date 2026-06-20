import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/enums.dart';
import 'ink_models.dart';

/// Spacing of the ruled background (grid / lines / dots), in scene units.
const double kPaperSpacing = 32;

/// Paints the ruled paper background. Cheap and only repaints when the
/// [style] changes, so it sits in its own layer below the ink.
class PaperPainter extends CustomPainter {
  PaperPainter({required this.style, required this.lineColor});

  final PaperStyle style;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (style == PaperStyle.plain) return;
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    switch (style) {
      case PaperStyle.plain:
        break;
      case PaperStyle.grid:
        for (double x = 0; x <= size.width; x += kPaperSpacing) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = 0; y <= size.height; y += kPaperSpacing) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case PaperStyle.lined:
        for (double y = 0; y <= size.height; y += kPaperSpacing) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case PaperStyle.dotted:
        // One batched draw call instead of tens of thousands of drawCircle.
        final dots = <Offset>[];
        for (double x = 0; x <= size.width; x += kPaperSpacing) {
          for (double y = 0; y <= size.height; y += kPaperSpacing) {
            dots.add(Offset(x, y));
          }
        }
        canvas.drawPoints(
          ui.PointMode.points,
          dots,
          Paint()
            ..color = lineColor
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round,
        );
    }
  }

  @override
  bool shouldRepaint(covariant PaperPainter old) =>
      old.style != style || old.lineColor != lineColor;
}

/// Paints the committed strokes. This is the static layer: it only repaints
/// when the stroke list reference changes (a stroke added / removed / restored),
/// not on every pointer sample.
class CommittedInkPainter extends CustomPainter {
  CommittedInkPainter(this.strokes);

  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      paintStroke(canvas, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant CommittedInkPainter old) =>
      !identical(old.strokes, strokes) || old.strokes.length != strokes.length;
}

/// Paints only the in-progress stroke, repainting on the [Listenable] tick so
/// the live ink follows the pen without rebuilding the widget tree.
class ActiveInkPainter extends CustomPainter {
  ActiveInkPainter({required this.listenable, required this.current})
    : super(repaint: listenable);

  final Listenable listenable;
  final ValueGetter<Stroke?> current;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = current();
    if (stroke != null) paintStroke(canvas, stroke);
  }

  @override
  bool shouldRepaint(covariant ActiveInkPainter old) => true;
}

/// Draws one stroke. Highlighter ink is grouped into a translucent layer so its
/// own overlapping segments don't compound into dark blotches.
void paintStroke(Canvas canvas, Stroke stroke) {
  if (stroke.points.isEmpty) return;
  final path = stroke.path;

  if (stroke.tool == InkTool.highlighter) {
    final layer = Paint()..color = const Color(0xFF000000).withValues(alpha: 0.32);
    canvas.saveLayer(stroke.bounds, layer);
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke.color
        ..isAntiAlias = true
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
    return;
  }

  final paint = Paint()
    ..color = stroke.color
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;
  canvas.drawPath(path, paint);
}
