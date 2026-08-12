import 'dart:math' as math;
import 'dart:ui';

/// 数学工具函数集：距离、几何、矩形与路径辅助。


/// 两点欧氏距离。
double distanceBetween(Offset a, Offset b) => (a - b).distance;

/// 点 [p] 到线段 [a]-[b] 的最短距离。
double distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lengthSquared == 0) {
    return (p - a).distance;
  }
  // 参数 t = 点在 ab 上的投影比例，clamp 到 [0,1]
  final t =
      (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lengthSquared)
          .clamp(0.0, 1.0);
  final projection = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
  return (p - projection).distance;
}

/// 从两点构造规范化的 [Rect]（与起止顺序无关）。
Rect rectFromPoints(Offset a, Offset b) => Rect.fromLTRB(
      math.min(a.dx, b.dx),
      math.min(a.dy, b.dy),
      math.max(a.dx, b.dx),
      math.max(a.dy, b.dy),
    );

/// 多个矩形求并集；列表为空时返回 null。
Rect? unionOfRects(Iterable<Rect> rects) {
  Rect? result;
  for (final rect in rects) {
    result = result == null ? rect : result.expandToInclude(rect);
  }
  return result;
}

/// 以 [pivot] 为锚点缩放矩形。
Rect scaleRectAround(Rect rect, double factorX, double factorY, Offset pivot) =>
    Rect.fromLTRB(
      pivot.dx + (rect.left - pivot.dx) * factorX,
      pivot.dy + (rect.top - pivot.dy) * factorY,
      pivot.dx + (rect.right - pivot.dx) * factorX,
      pivot.dy + (rect.bottom - pivot.dy) * factorY,
    );

/// 向量角度（弧度，屏幕坐标系 y 向下，角度从 +x 轴顺时针）。
double angleOf(Offset v) => math.atan2(v.dy, v.dx);

/// 从 [origin] 出发、长度 [length]、方向 [angle] 弧度的偏移。
Offset polarOffset(Offset origin, double angle, double length) =>
    origin + Offset(math.cos(angle) * length, math.sin(angle) * length);

/// 角度插值（弧度，取最短路径）。
double lerpAngle(double a, double b, double t) {
  var delta = (b - a) % (2 * math.pi);
  if (delta > math.pi) delta -= 2 * math.pi;
  if (delta < -math.pi) delta += 2 * math.pi;
  return a + delta * t;
}

/// 数值钳制。
double clampDouble(double value, double min, double max) =>
    value < min ? min : (value > max ? max : value);

/// 将实线 Path 按 [dashPattern]（如 [6, 4]）转为虚线 Path。
///
/// 使用 PathMetrics 沿路径切分；此方法会产生新的 Path。
Path dashPath(Path source, List<double> dashPattern) {
  if (dashPattern.isEmpty) {
    return source;
  }
  final result = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    var draw = true;
    var index = 0;
    while (distance < metric.length) {
      final len = dashPattern[index % dashPattern.length];
      if (draw) {
        result.addPath(
          metric.extractPath(distance, distance + len),
          Offset.zero,
        );
      }
      distance += len;
      draw = !draw;
      index++;
    }
  }
  return result;
}

/// 文本转义（XML/SVG 用）。
String escapeXml(String input) => input
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
