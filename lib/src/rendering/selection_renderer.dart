import 'dart:ui';

import '../elements/canvas_element.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../utils/math_utils.dart';

/// 缩放手柄方位。
enum SelectionHandlePosition {
  topLeft,
  top,
  topRight,
  right,
  bottomRight,
  bottom,
  bottomLeft,
  left,
}

/// 选中装饰渲染器：选中框 + 8 向变换控制手柄（屏幕空间绘制，
/// 手柄恒定像素大小，保证任意缩放下可点选性一致）。
class SelectionRenderer {
  SelectionRenderer._();

  /// 手柄边长（屏幕像素）。
  static const double handleSize = 10.0;

  /// 手柄命中扩展（屏幕像素）。
  static const double handleHitPadding = 4.0;

  /// 选中框颜色。
  static const Color selectionColor = Color(0xFF1A73E8);

  /// 选中框线宽（屏幕像素）。
  static const double borderWidth = 1.5;

  /// 多元素包围盒（世界坐标）。
  static Rect unionBounds(List<CanvasElement> elements) {
    assert(elements.isNotEmpty);
    var result = elements.first.bounds;
    for (var i = 1; i < elements.length; i++) {
      result = result.expandToInclude(elements[i].bounds);
    }
    return result;
  }

  /// 世界包围盒 → 屏幕矩形。
  static Rect worldToScreen(Rect worldBounds, CanvasTransform transform) =>
      Rect.fromPoints(
        transform.worldToScreen(worldBounds.topLeft),
        transform.worldToScreen(worldBounds.bottomRight),
      );

  /// 8 个手柄的屏幕矩形。
  static List<Rect> handleRects(Rect screenRect) {
    const half = handleSize / 2;
    final left = screenRect.left - half;
    final centerX = screenRect.center.dx - half;
    final right = screenRect.right - half;
    final top = screenRect.top - half;
    final centerY = screenRect.center.dy - half;
    final bottom = screenRect.bottom - half;
    return [
      Rect.fromLTWH(left, top, handleSize, handleSize),
      Rect.fromLTWH(centerX, top, handleSize, handleSize),
      Rect.fromLTWH(right, top, handleSize, handleSize),
      Rect.fromLTWH(right, centerY, handleSize, handleSize),
      Rect.fromLTWH(right, bottom, handleSize, handleSize),
      Rect.fromLTWH(centerX, bottom, handleSize, handleSize),
      Rect.fromLTWH(left, bottom, handleSize, handleSize),
      Rect.fromLTWH(left, centerY, handleSize, handleSize),
    ];
  }

  /// 命中手柄；未命中返回 null。
  static SelectionHandlePosition? hitHandle(
    Offset screenPoint,
    Rect screenRect,
  ) {
    final rects = handleRects(screenRect);
    for (var i = 0; i < rects.length; i++) {
      if (rects[i].inflate(handleHitPadding).contains(screenPoint)) {
        return SelectionHandlePosition.values[i];
      }
    }
    return null;
  }

  /// 手柄对应的固定锚点（对角的点/边中点，世界坐标）。
  static Offset anchorFor(SelectionHandlePosition handle, Rect bounds) {
    switch (handle) {
      case SelectionHandlePosition.topLeft:
        return bounds.bottomRight;
      case SelectionHandlePosition.top:
        return bounds.bottomCenter;
      case SelectionHandlePosition.topRight:
        return bounds.bottomLeft;
      case SelectionHandlePosition.right:
        return bounds.centerLeft;
      case SelectionHandlePosition.bottomRight:
        return bounds.topLeft;
      case SelectionHandlePosition.bottom:
        return bounds.topCenter;
      case SelectionHandlePosition.bottomLeft:
        return bounds.topRight;
      case SelectionHandlePosition.left:
        return bounds.centerRight;
    }
  }

  /// 由锚点与当前指针位置计算新包围盒（带最小尺寸约束）。
  static Rect resizedBounds(
    SelectionHandlePosition handle,
    Rect startBounds,
    Offset currentWorld,
    double minSize,
  ) {
    final anchor = anchorFor(handle, startBounds);
    final rect = rectFromPoints(anchor, currentWorld);
    // 最小尺寸约束（保持锚点不动）。
    var left = rect.left, top = rect.top, right = rect.right, bottom = rect.bottom;
    if (right - left < minSize) {
      if (currentWorld.dx >= anchor.dx) {
        right = left + minSize;
      } else {
        left = right - minSize;
      }
    }
    if (bottom - top < minSize) {
      if (currentWorld.dy >= anchor.dy) {
        bottom = top + minSize;
      } else {
        top = bottom - minSize;
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// 绘制选中装饰（屏幕坐标系）。
  static void paint(
    Canvas canvas,
    Rect worldBounds,
    CanvasTransform transform, {
    bool showHandles = true,
    bool dashed = false,
  }) {
    final screenRect = worldToScreen(worldBounds, transform);
    final borderPaint = Paint()
      ..color = selectionColor
      ..strokeWidth = borderWidth
      ..style = PaintingStyle.stroke;

    final path = Path()..addRect(screenRect.inflate(borderWidth / 2));
    if (dashed) {
      canvas.drawPath(dashPath(path, const [5, 4]), borderPaint);
    } else {
      canvas.drawPath(path, borderPaint);
    }

    if (showHandles) {
      final handlePaint = Paint()..color = selectionColor;
      final fillPaint = Paint()..color = const Color(0xFFFFFFFF);
      for (final rect in handleRects(screenRect)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          fillPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          handlePaint,
        );
      }
    }
  }
}
