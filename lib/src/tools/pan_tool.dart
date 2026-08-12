import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../infinite_canvas/canvas_event.dart';
import 'canvas_tool.dart';

/// 平移工具：专用平移模式。
///
/// 声明 [consumesViewGestures] 为 true，手势层将单指拖拽直接
/// 路由为画布平移，本工具不接收指针事件。
class PanTool extends CanvasTool {
  static const String toolId = 'pan';

  @override
  String get id => toolId;

  @override
  String get name => '平移';

  @override
  IconData get icon => Icons.pan_tool_alt_outlined;

  @override
  bool get consumesViewGestures => true;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) =>
      const ToolResultNone();
}
