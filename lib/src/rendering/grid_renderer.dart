import 'dart:math' as math;
import 'dart:ui';

import '../infinite_canvas/canvas_transform.dart';

/// 网格类型。
enum GridType {
  /// 不显示网格。
  none,

  /// 网格线。
  lines,

  /// 点阵。
  dots,
}

/// 自适应密度网格渲染器。
///
/// 网格尺寸随缩放级别阶梯变化（SPEC 7.3），保证任意缩放下
/// 网格间距的屏幕像素落在合理区间。
class GridRenderer {
  GridRenderer._();

  /// 自适应网格尺寸（世界坐标单位）。
  static double adaptiveGridSize(double scale, {double baseSize = 50}) {
    if (scale < 0.25) return baseSize * 8;
    if (scale < 0.5) return baseSize * 4;
    if (scale < 1.0) return baseSize * 2;
    if (scale < 2.0) return baseSize;
    if (scale < 4.0) return baseSize / 2;
    return baseSize / 4;
  }

  /// 绘制网格（屏幕坐标系，覆盖整个视口）。
  static void paint(
    Canvas canvas,
    Size size,
    CanvasTransform transform, {
    GridType type = GridType.dots,
    Color color = const Color(0xFFE0E0E0),
    double baseSize = 50,
  }) {
    if (type == GridType.none || size.isEmpty) {
      return;
    }
    final gridSize = adaptiveGridSize(transform.scale, baseSize: baseSize);
    final visible = transform.visibleWorldRect(size);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    if (type == GridType.lines) {
      for (var x = (visible.left / gridSize).ceil() * gridSize;
          x <= visible.right;
          x += gridSize) {
        final sx = x * transform.scale + transform.offset.dx;
        canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), paint);
      }
      for (var y = (visible.top / gridSize).ceil() * gridSize;
          y <= visible.bottom;
          y += gridSize) {
        final sy = y * transform.scale + transform.offset.dy;
        canvas.drawLine(Offset(0, sy), Offset(size.width, sy), paint);
      }
    } else {
      final dotPaint = Paint()..color = color;
      final radius = 1.4;
      for (var x = (visible.left / gridSize).ceil() * gridSize;
          x <= visible.right;
          x += gridSize) {
        final sx = x * transform.scale + transform.offset.dx;
        for (var y = (visible.top / gridSize).ceil() * gridSize;
            y <= visible.bottom;
            y += gridSize) {
          final sy = y * transform.scale + transform.offset.dy;
          canvas.drawCircle(Offset(sx, sy), radius, dotPaint);
        }
      }
    }
  }

  /// 估算当前视口内网格元素数量（用于分帧渲染决策，备用）。
  static int estimateCount(Size size, CanvasTransform transform) {
    final gridSize = adaptiveGridSize(transform.scale);
    final cols = math.max(1, (size.width / (gridSize * transform.scale)).ceil());
    final rows = math.max(1, (size.height / (gridSize * transform.scale)).ceil());
    return cols * rows;
  }
}
