import 'dart:ui';

/// 画笔配置：颜色 / 线宽 / 透明度 / 平滑度。
class BrushSettings {
  const BrushSettings({
    this.color = const Color(0xFF000000),
    this.width = 2.0,
    this.opacity = 1.0,
    this.smoothing = 1.0,
  });

  /// 颜色。
  final Color color;

  /// 线宽（世界坐标单位）。
  final double width;

  /// 透明度 0.0 ~ 1.0。
  final double opacity;

  /// 路径平滑系数（RDP epsilon 缩放，越大保留细节越多）。
  final double smoothing;

  BrushSettings copyWith({
    Color? color,
    double? width,
    double? opacity,
    double? smoothing,
  }) =>
      BrushSettings(
        color: color ?? this.color,
        width: width ?? this.width,
        opacity: opacity ?? this.opacity,
        smoothing: smoothing ?? this.smoothing,
      );

  @override
  bool operator ==(Object other) =>
      other is BrushSettings &&
      other.color == color &&
      other.width == width &&
      other.opacity == opacity &&
      other.smoothing == smoothing;

  @override
  int get hashCode => Object.hash(color, width, opacity, smoothing);
}
