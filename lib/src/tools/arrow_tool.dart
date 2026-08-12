
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/arrow_element.dart';
import '../elements/canvas_element.dart';
import '../utils/uuid_generator.dart';
import 'canvas_tool.dart';

/// 箭头工具：拖拽绘制箭头（Shift 吸附 45°）。
class ArrowTool extends DragShapeTool {
  static const String toolId = 'arrow';

  @override
  String get id => toolId;

  @override
  String get name => '箭头';

  @override
  IconData get icon => Icons.arrow_outward;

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
    final style = brushStyle!;
    final headSize = style.strokeWidth * 4;
    return ArrowElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      start: start,
      end: constrained,
      style: style,
      opacity: brushOpacity,
      endHead: ArrowHeadStyle(
        type: ArrowHeadType.arrow,
        size: headSize < 10 ? 10 : headSize,
      ),
    );
  }

  @override
  void paintShape(Canvas canvas, Offset start, Offset end) {
    final constrained = constrainedEnd(start, end, angleSnap: true);
    final style = brushStyle!;
    final headSize = style.strokeWidth * 4;
    ArrowElementRenderer().render(
      canvas,
      ArrowElement(
        id: '',
        layerId: '',
        start: start,
        end: constrained,
        style: style,
        endHead: ArrowHeadStyle(
          type: ArrowHeadType.arrow,
          size: headSize < 10 ? 10 : headSize,
        ),
      ),
    );
  }
}
