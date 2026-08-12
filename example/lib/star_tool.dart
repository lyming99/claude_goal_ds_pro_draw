import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wenz_draw/wenz_draw.dart';

/// 自定义元素类型演示：五角星。
///
/// 演示 SDK 的扩展能力（SPEC Phase 6 / P6-2）：
/// 1. 自定义元素：继承 [CanvasElement]（不可变 + copyWith + toJson）；
/// 2. 自定义渲染器：实现 [ElementRenderer] 并通过注册中心注册；
/// 3. 自定义工具：继承 [DragShapeTool]，通过 ToolManager 注册。
class StarElement extends CanvasElement {
  const StarElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.center,
    required this.outerRadius,
    this.points = 5,
    this.stroke = const PaintStyle(),
    this.fill,
  });

  @override
  String get type => 'star';

  /// 中心点（世界坐标）。
  final Offset center;

  /// 外接半径。
  final double outerRadius;

  /// 尖角数量。
  final int points;

  /// 描边样式。
  final PaintStyle stroke;

  /// 填充样式。
  final PaintStyle? fill;

  @override
  Rect get bounds => Rect.fromCircle(
        center: center,
        radius: outerRadius + stroke.strokeWidth / 2 + 1,
      );

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) =>
      (worldPoint - center).distance <= outerRadius + tolerance;

  /// 星形顶点（世界坐标）。
  List<Offset> get vertices {
    final result = <Offset>[];
    final inner = outerRadius * 0.4;
    for (var i = 0; i < points * 2; i++) {
      final radius = i.isEven ? outerRadius : inner;
      final angle = -math.pi / 2 + i * math.pi / points;
      result.add(center + Offset(math.cos(angle), math.sin(angle)) * radius);
    }
    return result;
  }

  @override
  StarElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Offset? center,
    double? outerRadius,
    int? points,
    PaintStyle? stroke,
    PaintStyle? fill,
    bool clearFill = false,
  }) =>
      StarElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        center: center ?? this.center,
        outerRadius: outerRadius ?? this.outerRadius,
        points: points ?? this.points,
        stroke: stroke ?? this.stroke,
        fill: clearFill ? null : (fill ?? this.fill),
      );

  @override
  StarElement translate(Offset delta) => copyWith(center: center + delta);

  @override
  StarElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    return copyWith(
      center: Offset(
        anchor.dx + (center.dx - anchor.dx) * factorX,
        anchor.dy + (center.dy - anchor.dy) * fy,
      ),
      outerRadius: outerRadius * ((factorX + fy) / 2),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'center': {'x': center.dx, 'y': center.dy},
        'outerRadius': outerRadius,
        'points': points,
        'stroke': stroke.toJson(),
        if (fill != null) 'fill': fill!.toJson(),
      };

  static StarElement fromJson(Map<String, dynamic> json) {
    final c = (json['center'] as Map?)?.cast<String, dynamic>();
    return StarElement(
      id: json['id'] as String,
      layerId: json['layerId'] as String? ?? '',
      visible: json['visible'] as bool? ?? true,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      center: Offset(
        (c?['x'] as num?)?.toDouble() ?? 0,
        (c?['y'] as num?)?.toDouble() ?? 0,
      ),
      outerRadius: (json['outerRadius'] as num?)?.toDouble() ?? 20,
      points: json['points'] as int? ?? 5,
      stroke: json['stroke'] is Map
          ? PaintStyle.fromJson((json['stroke'] as Map).cast<String, dynamic>())
          : const PaintStyle(),
      fill: json['fill'] is Map
          ? PaintStyle.fromJson((json['fill'] as Map).cast<String, dynamic>())
          : null,
    );
  }
}

/// 星形渲染器。
class StarElementRenderer extends ElementRenderer<StarElement> {
  @override
  void render(Canvas canvas, StarElement element) {
    final path = Path();
    final vertices = element.vertices;
    path.moveTo(vertices.first.dx, vertices.first.dy);
    for (var i = 1; i < vertices.length; i++) {
      path.lineTo(vertices[i].dx, vertices[i].dy);
    }
    path.close();
    if (element.fill != null) {
      canvas.drawPath(path, element.fill!.toFillPaint());
    }
    canvas.drawPath(path, element.stroke.toPaint());
  }
}

/// 星形工具：按下定中心，拖拽定半径。
class StarTool extends DragShapeTool {
  static const String toolId = 'star';

  @override
  String get id => toolId;

  @override
  String get name => '星形';

  @override
  IconData get icon => Icons.star_outline;

  @override
  CanvasElement? buildElement(
    Offset start,
    Offset end,
    CanvasController controller,
  ) {
    final radius = (end - start).distance;
    if (radius < minSize) {
      return null;
    }
    return StarElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      center: start,
      outerRadius: radius,
      stroke: brushStyle!,
      fill: PaintStyle(color: brushStyle!.color.withValues(alpha: 0.15)),
      opacity: brushOpacity,
    );
  }

  @override
  void paintShape(Canvas canvas, Offset start, Offset end) {
    final radius = (end - start).distance;
    if (radius <= 0) {
      return;
    }
    StarElementRenderer().render(
      canvas,
      StarElement(
        id: '',
        layerId: '',
        center: start,
        outerRadius: radius,
        stroke: brushStyle!,
        fill: PaintStyle(color: brushStyle!.color.withValues(alpha: 0.15)),
      ),
    );
  }
}

/// 注册自定义星形元素 / 渲染器 / 工具（示例入口调用一次）。
void registerStarDemo(CanvasController controller) {
  ElementRendererRegistry.register(
    'star',
    StarElementRenderer(),
    fromJson: StarElement.fromJson,
  );
  controller.toolManager.registerTool(StarTool());
}
