
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/canvas_element.dart';
import '../elements/line_element.dart';
import '../utils/uuid_generator.dart';
import 'canvas_tool.dart';

/// 直线工具：拖拽绘制直线（Shift 吸附 45°）。
class LineTool extends DragShapeTool {
  static const String toolId = 'line';

  @override
  String get id => toolId;

  @override
  String get name => '直线';

  @override
  IconData get icon => Icons.horizontal_rule_outlined;

  @override
  CanvasElement? buildElement(
    Offset start,
    Offset end,
    CanvasController controller,
  ) {
    final constrained = constrainedEnd(start, end, angleSnap: true);
    if (isTooSmall(start, constrained)) {
      return null;
    }
    return LineElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      start: start,
      end: constrained,
      style: brushStyle!,
      opacity: brushOpacity,
    );
  }

  @override
  void paintShape(Canvas canvas, Offset start, Offset end) {
    final constrained = constrainedEnd(start, end, angleSnap: true);
    canvas.drawLine(start, constrained, brushStyle!.toPaint());
  }
}
