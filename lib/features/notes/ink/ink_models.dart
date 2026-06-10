import 'dart:convert';
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

/// An in-memory pen stroke: the raw input points (with pressure) plus style.
/// Points are kept as vectors so the outline can be recomputed at any zoom.
class Stroke {
  Stroke({
    required this.points,
    required this.color,
    required this.width,
  });

  final List<PointVector> points;
  final Color color;
  final double width;

  /// Serialize just the points; color/width are stored as DB columns.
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

  /// Tunable feel of the ink. simulatePressure gives a natural taper even on
  /// devices that report flat pressure (e.g. emulators / capacitive touch).
  StrokeOptions get options => StrokeOptions(
        size: width,
        thinning: 0.6,
        smoothing: 0.5,
        streamline: 0.5,
        simulatePressure: true,
      );

  /// Build a fillable outline path for this stroke.
  Path toPath() {
    final outline = getStroke(points, options: options);
    final path = Path();
    if (outline.isEmpty) return path;
    path.moveTo(outline.first.dx, outline.first.dy);
    for (var i = 1; i < outline.length; i++) {
      path.lineTo(outline[i].dx, outline[i].dy);
    }
    path.close();
    return path;
  }
}
