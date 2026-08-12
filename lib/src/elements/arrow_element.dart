import 'dart:math' as math;
import 'dart:ui';

import '../canvas/paint_style.dart';
import '../utils/math_utils.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 箭头端点样式类型。
enum ArrowHeadType {
  /// 无箭头。
  none,

  /// 开口 V 形（描边）。
  arrow,

  /// 实心三角（填充）。
  triangle,

  /// 圆点（填充）。
  circle,
}

/// 箭头端点样式。
class ArrowHeadStyle {
  const ArrowHeadStyle({this.type = ArrowHeadType.arrow, this.size = 12});

  /// 端点类型。
  final ArrowHeadType type;

  /// 端点大小（世界坐标单位）。
  final double size;

  ArrowHeadStyle copyWith({ArrowHeadType? type, double? size}) =>
      ArrowHeadStyle(type: type ?? this.type, size: size ?? this.size);

  Map<String, dynamic> toJson() => {'type': type.index, 'size': size};

  static ArrowHeadStyle fromJson(Map<String, dynamic> json) => ArrowHeadStyle(
        type: ArrowHeadType.values[json['type'] as int? ?? 1],
        size: (json['size'] as num?)?.toDouble() ?? 12,
      );

  @override
  bool operator ==(Object other) =>
      other is ArrowHeadStyle && other.type == type && other.size == size;

  @override
  int get hashCode => Object.hash(type, size);
}

/// 箭头元素（两端可独立配置端点样式）。
class ArrowElement extends CanvasElement {
  const ArrowElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.start,
    required this.end,
    this.style = const PaintStyle(),
    this.endHead = const ArrowHeadStyle(),
    this.startHead = const ArrowHeadStyle(type: ArrowHeadType.none),
  });

  @override
  String get type => 'arrow';

  /// 起点（世界坐标）。
  final Offset start;

  /// 终点（世界坐标）。
  final Offset end;

  /// 描边样式。
  final PaintStyle style;

  /// 终点（尖端）样式。
  final ArrowHeadStyle endHead;

  /// 起点样式。
  final ArrowHeadStyle startHead;

  @override
  Rect get bounds {
    final maxHead = math.max(endHead.size, startHead.size);
    final pad = math.max(style.strokeWidth / 2, maxHead / 2) + 1;
    return rectFromPoints(start, end).inflate(pad);
  }

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) =>
      distanceToSegment(worldPoint, start, end) <=
      tolerance + style.strokeWidth / 2;

  @override
  ArrowElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Offset? start,
    Offset? end,
    PaintStyle? style,
    ArrowHeadStyle? endHead,
    ArrowHeadStyle? startHead,
  }) =>
      ArrowElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        start: start ?? this.start,
        end: end ?? this.end,
        style: style ?? this.style,
        endHead: endHead ?? this.endHead,
        startHead: startHead ?? this.startHead,
      );

  @override
  ArrowElement translate(Offset delta) =>
      copyWith(start: start + delta, end: end + delta);

  @override
  ArrowElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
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
        'endHead': endHead.toJson(),
        'startHead': startHead.toJson(),
      };

  static ArrowElement fromJson(Map<String, dynamic> json) {
    Offset offset(Object? v) {
      if (v is Map) {
        return Offset(
          (v['x'] as num?)?.toDouble() ?? 0,
          (v['y'] as num?)?.toDouble() ?? 0,
        );
      }
      return Offset.zero;
    }

    return ArrowElement(
      id: json['id'] as String,
      layerId: json['layerId'] as String? ?? '',
      visible: json['visible'] as bool? ?? true,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      start: offset(json['start']),
      end: offset(json['end']),
      style: json['style'] is Map
          ? PaintStyle.fromJson((json['style'] as Map).cast<String, dynamic>())
          : const PaintStyle(),
      endHead: json['endHead'] is Map
          ? ArrowHeadStyle.fromJson(
              (json['endHead'] as Map).cast<String, dynamic>())
          : const ArrowHeadStyle(),
      startHead: json['startHead'] is Map
          ? ArrowHeadStyle.fromJson(
              (json['startHead'] as Map).cast<String, dynamic>())
          : const ArrowHeadStyle(type: ArrowHeadType.none),
    );
  }
}

/// 箭头渲染器。
class ArrowElementRenderer extends ElementRenderer<ArrowElement> {
  @override
  void render(Canvas canvas, ArrowElement element) {
    final style = element.style;
    final paint = style.toPaint();
    final delta = element.end - element.start;
    final length = delta.distance;
    if (length == 0) {
      return;
    }
    final unit = delta / length;
    final perp = Offset(-unit.dy, unit.dx);

    // 主线：两端按端点大小回缩。
    final lineStart = element.start + unit * _headLength(element.startHead);
    final lineEnd = element.end - unit * _headLength(element.endHead);
    final path = Path()
      ..moveTo(lineStart.dx, lineStart.dy)
      ..lineTo(lineEnd.dx, lineEnd.dy);
    if (style.dashPattern != null && style.dashPattern!.isNotEmpty) {
      canvas.drawPath(dashPath(path, style.dashPattern!), paint);
    } else {
      canvas.drawPath(path, paint);
    }

    _drawHead(canvas, element.end, -unit, perp, element.endHead, style);
    _drawHead(canvas, element.start, unit, perp, element.startHead, style);
  }

  double _headLength(ArrowHeadStyle head) {
    if (head.type == ArrowHeadType.none) {
      return 0;
    }
    return head.size * (head.type == ArrowHeadType.circle ? 0.4 : 0.8);
  }

  void _drawHead(
    Canvas canvas,
    Offset tip,
    Offset backDir,
    Offset perp,
    ArrowHeadStyle head,
    PaintStyle style,
  ) {
    if (head.type == ArrowHeadType.none) {
      return;
    }
    final size = head.size;
    final base = tip + backDir * size;
    final paint = Paint()..color = style.color;
    switch (head.type) {
      case ArrowHeadType.arrow:
        final left = base + perp * size * 0.5;
        final right = base - perp * size * 0.5;
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = style.strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final path = Path()
          ..moveTo(left.dx, left.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(right.dx, right.dy);
        canvas.drawPath(path, paint);
      case ArrowHeadType.triangle:
        final left = base + perp * size * 0.6;
        final right = base - perp * size * 0.6;
        final path = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(left.dx, left.dy)
          ..lineTo(right.dx, right.dy)
          ..close();
        canvas.drawPath(path, Paint()..color = style.color);
      case ArrowHeadType.circle:
        canvas.drawCircle(tip + backDir * size * 0.4, size * 0.45, paint);
      case ArrowHeadType.none:
        break;
    }
  }
}
