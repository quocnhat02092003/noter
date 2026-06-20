import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

import '../../../core/enums.dart';

/// An in-memory pen stroke: the raw input points (with pressure) plus style.
///
/// Points are kept as vectors so the outline can be recomputed at any zoom.
/// The fillable outline [path] is computed lazily and cached — for committed
/// strokes it's built once; for the live stroke it rebuilds only when the
/// point count grows. This caching is what keeps drawing smooth as a note
/// accumulates hundreds of strokes.
class Stroke {
  Stroke({
    required this.points,
    required this.color,
    required this.width,
    this.tool = InkTool.pen,
  });

  final List<PointVector> points;
  final Color color;
  final double width;
  final InkTool tool;

  Path? _cachedPath;
  int _cachedForLength = -1;

  /// Serialize just the points; color/width/tool are stored as DB columns.
  String pointsToJson() {
    return jsonEncode(
      points.map((p) => [p.x, p.y, p.pressure]).toList(growable: false),
    );
  }

  static List<PointVector> pointsFromJson(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) {
      final t = e as List<dynamic>;
      return PointVector(
        (t[0] as num).toDouble(),
        (t[1] as num).toDouble(),
        t[2] == null ? null : (t[2] as num).toDouble(),
      );
    }).toList();
  }

  /// True when the device reported genuine, varying pressure (e.g. an S-Pen).
  /// When pressure is flat (capacitive touch, mouse) we let perfect_freehand
  /// simulate a velocity-based taper instead.
  bool get _hasRealPressure {
    if (points.length < 3) return false;
    var min = double.infinity;
    var max = double.negativeInfinity;
    for (final p in points) {
      final v = p.pressure ?? 0.5;
      if (v < min) min = v;
      if (v > max) max = v;
    }
    return (max - min) > 0.06;
  }

  /// Tunable feel of the ink, per instrument.
  StrokeOptions get options {
    final real = _hasRealPressure;
    switch (tool) {
      case InkTool.pen:
        return StrokeOptions(
          size: width,
          thinning: 0.55,
          smoothing: 0.5,
          streamline: 0.45,
          simulatePressure: !real,
        );
      case InkTool.pencil:
        return StrokeOptions(
          size: width * 0.9,
          thinning: 0.35,
          smoothing: 0.62,
          streamline: 0.55,
          simulatePressure: !real,
        );
      case InkTool.highlighter:
        // Flat, wide nib; no taper so it reads like a marker.
        return StrokeOptions(
          size: width * 2.4,
          thinning: 0.0,
          smoothing: 0.65,
          streamline: 0.62,
          simulatePressure: false,
        );
    }
  }

  /// Build (and cache) a fillable outline path for this stroke.
  Path get path {
    if (_cachedPath != null && _cachedForLength == points.length) {
      return _cachedPath!;
    }
    final outline = getStroke(points, options: options);
    final path = Path();
    if (outline.isNotEmpty) {
      path.moveTo(outline.first.dx, outline.first.dy);
      for (var i = 1; i < outline.length; i++) {
        path.lineTo(outline[i].dx, outline[i].dy);
      }
      path.close();
    }
    _cachedPath = path;
    _cachedForLength = points.length;
    return path;
  }

  /// Whether [scene] (in canvas coordinates) is within [radius] of this stroke,
  /// used by the eraser for hit-testing.
  bool hitTest(Offset scene, double radius) {
    final reach = radius + width;
    for (final p in points) {
      final dx = p.x - scene.dx;
      final dy = p.y - scene.dy;
      if (dx * dx + dy * dy <= reach * reach) return true;
    }
    // Also test segment midpoints so sparse fast strokes are still catchable.
    for (var i = 1; i < points.length; i++) {
      final mx = (points[i].x + points[i - 1].x) / 2;
      final my = (points[i].y + points[i - 1].y) / 2;
      final dx = mx - scene.dx;
      final dy = my - scene.dy;
      if (dx * dx + dy * dy <= reach * reach) return true;
    }
    return false;
  }

  /// Bounding box of the raw points, padded by the nib width.
  Rect get bounds {
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final p in points) {
      minX = math.min(minX, p.x);
      minY = math.min(minY, p.y);
      maxX = math.max(maxX, p.x);
      maxY = math.max(maxY, p.y);
    }
    if (minX == double.infinity) return Rect.zero;
    return Rect.fromLTRB(minX, minY, maxX, maxY).inflate(width * 3);
  }
}
