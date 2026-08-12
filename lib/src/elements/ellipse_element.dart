import 'dart:math' as math;
import 'dart:ui';

import '../canvas/paint_style.dart';
import '../utils/math_utils.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 椭圆元素（描边 + 可选填充）。
class EllipseElement extends CanvasElement {
  const EllipseElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.rect,
    this.stroke = const PaintStyle(),
    this.fill,
  });

  @override
  String get type => 'ellipse';

  /// 外接矩形（世界坐标）。
  final Rect rect;

  /// 描边样式。
  final PaintStyle stroke;

  /// 填充样式（null 表示不填充）。
  final PaintStyle? fill;

  @override
  Rect get bounds => rect;

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) {
    final rx = rect.width / 2;
    final ry = rect.height / 2;
    if (rx <= 0 || ry <= 0) {
      return rect.inflate(tolerance).contains(worldPoint);
    }
    final center = rect.center;
    final nx = (worldPoint.dx - center.dx) / rx;
    final ny = (worldPoint.dy - center.dy) / ry;
    final norm = math.sqrt(nx * nx + ny * ny);
    final minRadius = math.min(rx, ry);
    final threshold = (tolerance + stroke.strokeWidth / 2) / minRadius;
    if (fill != null) {
      return norm <= 1 + threshold;
    }
    return (norm - 1).abs() <= threshold;
  }

  @override
  EllipseElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Rect? rect,
    PaintStyle? stroke,
    PaintStyle? fill,
    bool clearFill = false,
  }) =>
      EllipseElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        rect: rect ?? this.rect,
        stroke: stroke ?? this.stroke,
        fill: clearFill ? null : (fill ?? this.fill),
      );

  @override
  EllipseElement translate(Offset delta) => copyWith(rect: rect.shift(delta));

  @override
  EllipseElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    return copyWith(rect: scaleRectAround(rect, factorX, fy, anchor));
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
        'stroke': stroke.toJson(),
        if (fill != null) 'fill': fill!.toJson(),
      };

  static EllipseElement fromJson(Map<String, dynamic> json) {
    final r = (json['rect'] as Map?)?.cast<String, dynamic>();
    return EllipseElement(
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
      stroke: json['stroke'] is Map
          ? PaintStyle.fromJson((json['stroke'] as Map).cast<String, dynamic>())
          : const PaintStyle(),
      fill: json['fill'] is Map
          ? PaintStyle.fromJson((json['fill'] as Map).cast<String, dynamic>())
          : null,
    );
  }
}

/// 椭圆渲染器。
class EllipseElementRenderer extends ElementRenderer<EllipseElement> {
  @override
  void render(Canvas canvas, EllipseElement element) {
    final fill = element.fill;
    if (fill != null) {
      canvas.drawOval(element.rect, fill.toFillPaint());
    }
    final style = element.stroke;
    if (style.dashPattern == null) {
      canvas.drawOval(element.rect, style.toPaint());
    } else {
      final path = Path()..addOval(element.rect);
      canvas.drawPath(dashPath(path, style.dashPattern!), style.toPaint());
    }
  }
}
