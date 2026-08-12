
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/canvas_element.dart';
import '../elements/ellipse_element.dart';
import '../utils/math_utils.dart';
import '../utils/uuid_generator.dart';
import 'canvas_tool.dart';

/// 椭圆工具：拖拽绘制椭圆（Shift 约束正圆）。
class EllipseTool extends DragShapeTool {
  static const String toolId = 'ellipse';

  @override
  String get id => toolId;

  @override
  String get name => '椭圆';

  @override
  IconData get icon => Icons.circle_outlined;

  @override
  CanvasElement? buildElement(
    Offset start,
    Offset end,
    CanvasController controller,
  ) {
    final constrained = constrainedEnd(start, end);
    final rect = rectFromPoints(start, constrained);
    if (rect.width < minSize || rect.height < minSize) {
      return null;
    }
    return EllipseElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      rect: rect,
      stroke: brushStyle!,
      opacity: brushOpacity,
    );
  }

  @override
  void paintShape(Canvas canvas, Offset start, Offset end) {
    final constrained = constrainedEnd(start, end);
    canvas.drawOval(rectFromPoints(start, constrained), brushStyle!.toPaint());
  }
}
