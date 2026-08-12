import 'dart:ui';

import '../canvas/paint_style.dart';
import '../utils/math_utils.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 矩形元素（支持圆角、描边 + 可选填充）。
class RectElement extends CanvasElement {
  const RectElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.rect,
    this.borderRadius = 0,
    this.stroke = const PaintStyle(),
    this.fill,
  });

  @override
  String get type => 'rect';

  /// 矩形区域（世界坐标）。
  final Rect rect;

  /// 圆角半径。
  final double borderRadius;

  /// 描边样式。
  final PaintStyle stroke;

  /// 填充样式（null 表示不填充）。
  final PaintStyle? fill;

  @override
  Rect get bounds => rect;

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) {
    final inflated = bounds.inflate(tolerance);
    if (!inflated.contains(worldPoint)) {
      return false;
    }
    if (fill != null) {
      return bounds.contains(worldPoint);
    }
    if (borderRadius <= 0) {
      // 仅描边：判断点到四条边或圆角区域的距离。
      final tl = bounds.topLeft;
      final tr = bounds.topRight;
      final br = bounds.bottomRight;
      final bl = bounds.bottomLeft;
      final threshold = tolerance + stroke.strokeWidth / 2;
      return distanceToSegment(worldPoint, tl, tr) <= threshold ||
          distanceToSegment(worldPoint, tr, br) <= threshold ||
          distanceToSegment(worldPoint, br, bl) <= threshold ||
          distanceToSegment(worldPoint, bl, tl) <= threshold;
    }
    // 圆角 + 仅描边：近似判断（点在内框外、外框内视为命中）。
    final inner = bounds.deflate(borderRadius);
    return !inner.contains(worldPoint) && bounds.contains(worldPoint) ||
        _nearRoundedBorder(worldPoint, tolerance + stroke.strokeWidth / 2);
  }

  bool _nearRoundedBorder(Offset p, double threshold) {
    final r = borderRadius;
    final corners = <(Offset, double)>[
      (bounds.topLeft.translate(r, r), r),
      (bounds.topRight.translate(-r, r), r),
      (bounds.bottomRight.translate(-r, -r), r),
      (bounds.bottomLeft.translate(r, -r), r),
    ];
    for (final (center, radius) in corners) {
      final d = (p - center).distance;
      if (d >= radius - threshold - stroke.strokeWidth / 2 &&
          d <= radius + threshold + stroke.strokeWidth / 2) {
        return true;
      }
    }
    return false;
  }

  @override
  RectElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Rect? rect,
    double? borderRadius,
    PaintStyle? stroke,
    PaintStyle? fill,
    bool clearFill = false,
  }) =>
      RectElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        rect: rect ?? this.rect,
        borderRadius: borderRadius ?? this.borderRadius,
        stroke: stroke ?? this.stroke,
        fill: clearFill ? null : (fill ?? this.fill),
      );

  @override
  RectElement translate(Offset delta) => copyWith(rect: rect.shift(delta));

  @override
  RectElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    return copyWith(
      rect: scaleRectAround(rect, factorX, fy, anchor),
      borderRadius: borderRadius * ((factorX + fy) / 2),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'rect': {
          'left': rect.left,
          'top': rect.top,
          'width': rect.width,
          'height': rect.height,
        },
        'borderRadius': borderRadius,
        'stroke': stroke.toJson(),
        if (fill != null) 'fill': fill!.toJson(),
      };

  static RectElement fromJson(Map<String, dynamic> json) {
    final r = (json['rect'] as Map?)?.cast<String, dynamic>();
    return RectElement(
      id: json['id'] as String,
      layerId: json['layerId'] as String? ?? '',
      visible: json['visible'] as bool? ?? true,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      rect: r == null
          ? Rect.zero
          : Rect.fromLTWH(
              (r['left'] as num?)?.toDouble() ?? 0,
              (r['top'] as num?)?.toDouble() ?? 0,
              (r['width'] as num?)?.toDouble() ?? 0,
              (r['height'] as num?)?.toDouble() ?? 0,
            ),
      borderRadius: (json['borderRadius'] as num?)?.toDouble() ?? 0,
      stroke: json['stroke'] is Map
          ? PaintStyle.fromJson((json['stroke'] as Map).cast<String, dynamic>())
          : const PaintStyle(),
      fill: json['fill'] is Map
          ? PaintStyle.fromJson((json['fill'] as Map).cast<String, dynamic>())
          : null,
    );
  }
}

/// 矩形渲染器。
class RectElementRenderer extends ElementRenderer<RectElement> {
  @override
  void render(Canvas canvas, RectElement element) {
    final fill = element.fill;
    if (fill != null) {
      if (element.borderRadius > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            element.rect,
            Radius.circular(element.borderRadius),
          ),
          fill.toFillPaint(),
        );
      } else {
        canvas.drawRect(element.rect, fill.toFillPaint());
      }
    }
    final style = element.stroke;
    final paint = style.toPaint();
    if (element.borderRadius > 0) {
      final path = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            element.rect,
            Radius.circular(element.borderRadius),
          ),
        );
      canvas.drawPath(
        style.dashPattern == null ? path : dashPath(path, style.dashPattern!),
        paint,
      );
    } else {
      if (style.dashPattern == null) {
        canvas.drawRect(element.rect, paint);
      } else {
        final path = Path()..addRect(element.rect);
        canvas.drawPath(dashPath(path, style.dashPattern!), paint);
      }
    }
  }
}
