import 'package:flutter/material.dart';

import 'ink_models.dart';

/// Paints committed strokes plus the one currently being drawn.
class InkPainter extends CustomPainter {
  InkPainter({required this.strokes, this.current});

  final List<Stroke> strokes;
  final Stroke? current;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      _paintStroke(canvas, stroke);
    }
    if (current != null) {
      _paintStroke(canvas, current!);
    }
  }

  void _paintStroke(Canvas canvas, Stroke stroke) {
    if (stroke.points.isEmpty) return;
    final paint = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(stroke.toPath(), paint);
  }

  @override
  bool shouldRepaint(covariant InkPainter old) =>
      old.strokes != strokes || old.current != current;
}
