
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/text_element.dart';
import '../infinite_canvas/canvas_event.dart';
import '../utils/uuid_generator.dart';
import 'canvas_tool.dart';

/// 文本工具：点击放置文本元素并进入编辑状态。
class TextTool extends CanvasTool {
  static const String toolId = 'text';

  @override
  String get id => toolId;

  @override
  String get name => '文本';

  @override
  IconData get icon => Icons.text_fields_outlined;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) {
    if (event is! CanvasPointerDownEvent) {
      return const ToolResultNone();
    }
    if (controller.isActiveLayerLocked) {
      return const ToolResultConsumed();
    }
    final brush = controller.brushSettings;
    final element = TextElement(
      id: UuidGenerator.generate(),
      layerId: controller.activeLayerId,
      position: event.worldPoint,
      text: '文本',
      style: TextStyle(fontSize: 24, color: brush.color),
      opacity: brush.opacity,
    );
    controller.commitElement(element);
    controller.beginTextEdit(element.id);
    return const ToolResultConsumed();
  }
}
