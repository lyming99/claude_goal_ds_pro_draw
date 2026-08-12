import 'dart:ui';

import '../canvas/paint_style.dart';
import '../utils/math_utils.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 直线元素。
class LineElement extends CanvasElement {
  const LineElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.start,
    required this.end,
    this.style = const PaintStyle(),
  });

  @override
  String get type => 'line';

  /// 起点（世界坐标）。
  final Offset start;

  /// 终点（世界坐标）。
  final Offset end;

  /// 描边样式。
  final PaintStyle style;

  @override
  Rect get bounds => rectFromPoints(start, end).inflate(style.strokeWidth / 2 + 1);

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) =>
      distanceToSegment(worldPoint, start, end) <=
      tolerance + style.strokeWidth / 2;

  @override
  LineElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Offset? start,
    Offset? end,
    PaintStyle? style,
  }) =>
      LineElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        start: start ?? this.start,
        end: end ?? this.end,
        style: style ?? this.style,
      );

  @override
  LineElement translate(Offset delta) =>
      copyWith(start: start + delta, end: end + delta);

  @override
  LineElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    Offset scale(Offset p) => Offset(
          anchor.dx + (p.dx - anchor.dx) * factorX,
          anchor.dy + (p.dy - anchor.dy) * fy,
        );
    return copyWith(start: scale(start), end: scale(end));
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'start': {'x': start.dx, 'y': start.dy},
        'end': {'x': end.dx, 'y': end.dy},
        'style': style.toJson(),
      };

  static LineElement fromJson(Map<String, dynamic> json) => LineElement(
        id: json['id'] as String,
        layerId: json['layerId'] as String? ?? '',
        visible: json['visible'] as bool? ?? true,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        zIndex: json['zIndex'] as int? ?? 0,
        start: _offsetFromJson(json['start']),
        end: _offsetFromJson(json['end']),
        style: json['style'] is Map
            ? PaintStyle.fromJson((json['style'] as Map).cast<String, dynamic>())
            : const PaintStyle(),
      );

  static Offset _offsetFromJson(Object? json) {
    if (json is Map) {
      return Offset(
        (json['x'] as num?)?.toDouble() ?? 0,
        (json['y'] as num?)?.toDouble() ?? 0,
      );
    }
    return Offset.zero;
  }
}

/// 直线渲染器。
class LineElementRenderer extends ElementRenderer<LineElement> {
  @override
  void render(Canvas canvas, LineElement element) {
    final style = element.style;
    final dash = style.dashPattern;
    if (dash == null || dash.isEmpty) {
      canvas.drawLine(element.start, element.end, style.toPaint());
      return;
    }
    final path = Path()
      ..moveTo(element.start.dx, element.start.dy)
      ..lineTo(element.end.dx, element.end.dy);
    canvas.drawPath(dashPath(path, dash), style.toPaint());
  }
}
