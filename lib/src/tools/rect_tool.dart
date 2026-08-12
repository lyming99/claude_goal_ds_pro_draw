
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/canvas_element.dart';
import '../elements/rect_element.dart';
import '../utils/math_utils.dart';
import '../utils/uuid_generator.dart';
import 'canvas_tool.dart';

/// 矩形工具：拖拽绘制矩形（Shift 约束正方形）。
class RectTool extends DragShapeTool {
  static const String toolId = 'rect';

  @override
  String get id => toolId;

  @override
  String get name => '矩形';

  @override
  IconData get icon => Icons.crop_square_outlined;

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
    return RectElement(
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
    final rect = rectFromPoints(start, constrained);
    canvas.drawRect(rect, brushStyle!.toPaint());
  }
}
