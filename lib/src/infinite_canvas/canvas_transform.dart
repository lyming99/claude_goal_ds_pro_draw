
import 'package:flutter/rendering.dart';

/// 不可变的 2D 仿射变换（平移 + 缩放）。
///
/// 三层坐标系中的 Screen ↔ World 映射：
/// ```text
/// screenPoint = worldPoint * scale + offset
/// worldPoint  = (screenPoint - offset) / scale
/// ```
class CanvasTransform {
  /// 缩放比例，默认 1.0，范围 0.1 ~ 10.0。
  final double scale;

  /// 画布原点（世界坐标 0,0）在屏幕上的位置。
  final Offset offset;

  const CanvasTransform({this.scale = 1.0, this.offset = Offset.zero});

  /// 单位变换。
  static const CanvasTransform identity = CanvasTransform();

  /// 缩放范围（与 [CanvasTransform] 全局约定一致）。
  static const double minScale = 0.1;
  static const double maxScale = 10.0;

  /// 屏幕坐标 → 世界坐标。
  Offset screenToWorld(Offset screenPoint) =>
      (screenPoint - offset) / scale;

  /// 世界坐标 → 屏幕坐标。
  Offset worldToScreen(Offset worldPoint) => worldPoint * scale + offset;

  /// 视口在世界坐标系中的可见矩形。
  Rect visibleWorldRect(Size viewportSize) => Rect.fromLTWH(
        -offset.dx / scale,
        -offset.dy / scale,
        viewportSize.width / scale,
        viewportSize.height / scale,
      );

  /// 平移（返回新实例）。
  CanvasTransform pan(Offset delta) => copyWith(offset: offset + delta);

  /// 以 [focalPoint]（屏幕坐标）为焦点缩放：缩放前后焦点下的世界点
  /// 保持在屏幕同一位置。
  CanvasTransform zoomTo(double newScale, Offset focalPoint) {
    final clamped = newScale.clamp(minScale, maxScale).toDouble();
    final worldPoint = screenToWorld(focalPoint);
    return CanvasTransform(
      scale: clamped,
      offset: Offset(
        focalPoint.dx - worldPoint.dx * clamped,
        focalPoint.dy - worldPoint.dy * clamped,
      ),
    );
  }

  /// 重置为初始状态。
  CanvasTransform reset() => const CanvasTransform();

  /// 变换矩阵（用于 Canvas.transform / Matrix4 场景，列主序）。
  Matrix4 toMatrix4() => Matrix4(
        scale, 0, 0, 0, //
        0, scale, 0, 0, //
        0, 0, 1, 0, //
        offset.dx, offset.dy, 0, 1,
      );

  CanvasTransform copyWith({double? scale, Offset? offset}) => CanvasTransform(
        scale: scale ?? this.scale,
        offset: offset ?? this.offset,
      );

  @override
  bool operator ==(Object other) =>
      other is CanvasTransform &&
      other.scale == scale &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(scale, offset);

  @override
  String toString() => 'CanvasTransform(scale: $scale, offset: $offset)';
}
