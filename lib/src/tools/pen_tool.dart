
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../canvas/paint_style.dart';
import '../elements/path_element.dart';
import '../infinite_canvas/canvas_event.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../utils/path_simplifier.dart';
import '../utils/uuid_generator.dart';
import 'brush_settings.dart';
import 'canvas_tool.dart';

/// 画笔工具：自由绘制路径（支持压感 + RDP 路径简化）。
class PenTool extends CanvasTool {
  static const String toolId = 'pen';

  @override
  String get id => toolId;

  final List<PathPoint> _points = [];
  bool _active = false;
  double _scale = 1.0;
  PaintStyle _style = const PaintStyle();
  double _opacity = 1.0;
  String _layerId = '';

  /// 子类可覆写以定制笔触样式（如荧光笔）。
  PaintStyle resolveStyle(BrushSettings brush) =>
      PaintStyle(color: brush.color, strokeWidth: brush.width);

  /// 子类可覆写以定制元素透明度（如荧光笔半透明）。
  double resolveOpacity(BrushSettings brush) => brush.opacity;

  @override
  String get name => '画笔';

  @override
  IconData get icon => Icons.edit_outlined;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) {
    switch (event) {
      case CanvasPointerDownEvent():
        if (controller.isActiveLayerLocked) {
          return const ToolResultConsumed();
        }
        _points
          ..clear()
          ..add(PathPoint(
            position: event.worldPoint,
            pressure: event.pressure,
            timestamp: event.timeStamp.inMilliseconds.toDouble(),
          ));
        _active = true;
        _scale = event.transform.scale;
        final brush = controller.brushSettings;
        _style = resolveStyle(brush);
        _opacity = resolveOpacity(brush);
        _layerId = controller.activeLayerId;
        controller.markPreviewDirty();
        return const ToolResultConsumed();
      case CanvasPointerMoveEvent():
        if (!_active) {
          return const ToolResultNone();
        }
        final last = _points.last.position;
        // 采样间隔：约 0.5 屏幕像素，避免点过密。
        if ((event.worldPoint - last).distance >= 0.5 / _scale) {
          _points.add(PathPoint(
            position: event.worldPoint,
            pressure: event.pressure,
            timestamp: event.timeStamp.inMilliseconds.toDouble(),
          ));
          controller.markPreviewDirty();
        }
        return const ToolResultConsumed();
      case CanvasPointerUpEvent():
        if (!_active) {
          return const ToolResultNone();
        }
        _active = false;
        final points = List<PathPoint>.from(_points);
        _points.clear();
        if (points.isEmpty) {
          return const ToolResultNone();
        }
        // RDP 简化：epsilon 约为 0.8 屏幕像素换算到世界坐标。
        final epsilon =
            (0.8 / _scale) / controller.brushSettings.smoothing.clamp(0.2, 5.0);
        final simplified = PathSimplifier.simplifyPathPoints(points, epsilon);
        final element = PathElement(
          id: UuidGenerator.generate(),
          layerId: _layerId,
          points: simplified,
          style: _style,
          opacity: _opacity,
        );
        return ToolResultElement(element);
      default:
        return const ToolResultNone();
    }
  }

  @override
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {
    if (!_active || _points.isEmpty) {
      return;
    }
    PathElementRenderer.drawPath(canvas, _points, _style);
  }
}
