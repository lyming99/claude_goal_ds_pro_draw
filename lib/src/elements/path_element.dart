import 'dart:ui';

import '../canvas/paint_style.dart';
import '../utils/math_utils.dart';
import '../utils/path_simplifier.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 路径采样点：支持压感与时间戳。
class PathPoint implements PathPointLike {
  const PathPoint({
    required this.position,
    this.pressure = 0.5,
    this.timestamp = 0,
  });

  /// 世界坐标。
  @override
  final Offset position;

  /// 压感 0.0 ~ 1.0。
  final double pressure;

  /// 时间戳（毫秒）。
  final double timestamp;

  PathPoint translated(Offset delta) => PathPoint(
        position: position + delta,
        pressure: pressure,
        timestamp: timestamp,
      );

  PathPoint scaled(double factorX, double factorY, Offset pivot) => PathPoint(
        position: Offset(
          pivot.dx + (position.dx - pivot.dx) * factorX,
          pivot.dy + (position.dy - pivot.dy) * factorY,
        ),
        pressure: pressure,
        timestamp: timestamp,
      );

  Map<String, dynamic> toJson() => {
        'x': position.dx,
        'y': position.dy,
        'pressure': pressure,
        'timestamp': timestamp,
      };

  static PathPoint fromJson(Map<String, dynamic> json) => PathPoint(
        position: Offset(
          (json['x'] as num).toDouble(),
          (json['y'] as num).toDouble(),
        ),
        pressure: (json['pressure'] as num?)?.toDouble() ?? 0.5,
        timestamp: (json['timestamp'] as num?)?.toDouble() ?? 0,
      );

  @override
  String toString() => 'PathPoint($position, p: $pressure)';
}

/// 自由路径元素：带压感的手绘笔迹。
class PathElement extends CanvasElement {
  const PathElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.points,
    this.style = const PaintStyle(),
  });

  @override
  String get type => 'path';

  /// 采样点列（世界坐标）。
  final List<PathPoint> points;

  /// 描边样式。
  final PaintStyle style;

  @override
  Rect get bounds {
    if (points.isEmpty) {
      return Rect.zero;
    }
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final p in points) {
      left = p.position.dx < left ? p.position.dx : left;
      top = p.position.dy < top ? p.position.dy : top;
      right = p.position.dx > right ? p.position.dx : right;
      bottom = p.position.dy > bottom ? p.position.dy : bottom;
    }
    final pad = style.strokeWidth / 2 + 1;
    return Rect.fromLTRB(left - pad, top - pad, right + pad, bottom + pad);
  }

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) {
    if (!bounds.inflate(tolerance).contains(worldPoint)) {
      return false;
    }
    final threshold = tolerance + style.strokeWidth / 2;
    if (points.length == 1) {
      return (points.first.position - worldPoint).distance <= threshold;
    }
    for (var i = 0; i < points.length - 1; i++) {
      if (distanceToSegment(worldPoint, points[i].position, points[i + 1].position) <=
          threshold) {
        return true;
      }
    }
    return false;
  }

  @override
  PathElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    List<PathPoint>? points,
    PaintStyle? style,
  }) =>
      PathElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        points: points ?? this.points,
        style: style ?? this.style,
      );

  @override
  PathElement translate(Offset delta) => copyWith(
        points: [for (final p in points) p.translated(delta)],
      );

  @override
  PathElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    return copyWith(
      points: [for (final p in points) p.scaled(factorX, fy, anchor)],
      style: style.copyWith(
        strokeWidth: style.strokeWidth * ((factorX + fy) / 2),
      ),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'points': [for (final p in points) p.toJson()],
        'style': style.toJson(),
      };

  static PathElement fromJson(Map<String, dynamic> json) => PathElement(
        id: json['id'] as String,
        layerId: json['layerId'] as String? ?? '',
        visible: json['visible'] as bool? ?? true,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        zIndex: json['zIndex'] as int? ?? 0,
        points: [
          for (final p in json['points'] as List? ?? const [])
            PathPoint.fromJson((p as Map).cast<String, dynamic>()),
        ],
        style: json['style'] is Map
            ? PaintStyle.fromJson((json['style'] as Map).cast<String, dynamic>())
            : const PaintStyle(),
      );
}

/// 自由路径渲染器：中点二次贝塞尔平滑 + 按压感分桶变宽描边。
class PathElementRenderer extends ElementRenderer<PathElement> {
  @override
  void render(Canvas canvas, PathElement element) =>
      drawPath(canvas, element.points, element.style);

  /// 绘制平滑路径（工具实时预览共用此入口）。
  static void drawPath(
    Canvas canvas,
    List<PathPoint> points,
    PaintStyle style,
  ) {
    if (points.isEmpty) {
      return;
    }
    if (points.length == 1) {
      canvas.drawCircle(
        points.first.position,
        style.strokeWidth / 2,
        Paint()..color = style.color,
      );
      return;
    }

    // 按压感将连续线段分桶（0.5px 步长），逐桶绘制平滑路径。
    final positions = [for (final p in points) p.position];
    final pressures = [for (final p in points) p.pressure];

    var runStart = 0;
    var bucket = _widthBucket(0, style, pressures);
    for (var i = 0; i < positions.length - 1; i++) {
      final next = _widthBucket(i + 1, style, pressures);
      if (next != bucket) {
        _drawSmoothRun(canvas, positions, runStart, i, bucket, style);
        runStart = i + 1;
        bucket = next;
      }
    }
    _drawSmoothRun(
        canvas, positions, runStart, positions.length - 1, bucket, style);
  }

  static double _widthBucket(
    int index,
    PaintStyle style,
    List<double> pressures,
  ) {
    final width = style.strokeWidth * (0.6 + 0.8 * pressures[index]);
    return (width * 2).round() / 2; // 0.5px 步长
  }

  static void _drawSmoothRun(
    Canvas canvas,
    List<Offset> points,
    int start,
    int end,
    double width,
    PaintStyle style,
  ) {
    if (end <= start) {
      return;
    }
    if (end == start + 1) {
      canvas.drawLine(
        points[start],
        points[end],
        Paint()
          ..color = style.color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    final path = Path()..moveTo(points[start].dx, points[start].dy);
    for (var i = start; i < end; i++) {
      final mid = Offset(
        (points[i].dx + points[i + 1].dx) / 2,
        (points[i].dy + points[i + 1].dy) / 2,
      );
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(points[end].dx, points[end].dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = style.color
        ..strokeWidth = width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }
}
