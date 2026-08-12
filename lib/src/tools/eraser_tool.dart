
import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import '../elements/element_registry.dart';
import '../infinite_canvas/canvas_event.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../utils/math_utils.dart';
import 'canvas_tool.dart';

/// 橡皮擦工具：擦除笔迹经过的元素（松手批量删除）。
class EraserTool extends CanvasTool {
  static const String toolId = 'eraser';

  @override
  String get id => toolId;

  /// 擦除半径（世界坐标单位）。
  static const double radius = 12.0;

  final Set<String> _hitIds = {};
  final List<Offset> _stroke = [];
  bool _active = false;
  Offset? _lastWorld;

  @override
  String get name => '橡皮擦';

  @override
  IconData get icon => Icons.cleaning_services_outlined;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) {
    switch (event) {
      case CanvasPointerDownEvent():
        _hitIds.clear();
        _stroke
          ..clear()
          ..add(event.worldPoint);
        _active = true;
        _lastWorld = event.worldPoint;
        _collectHits(event.worldPoint, controller);
        controller.markPreviewDirty();
        return const ToolResultConsumed();
      case CanvasPointerMoveEvent():
        if (!_active) {
          return const ToolResultNone();
        }
        _stroke.add(event.worldPoint);
        _collectHits(event.worldPoint, controller);
        controller.markPreviewDirty();
        return const ToolResultConsumed();
      case CanvasPointerUpEvent():
        if (!_active) {
          return const ToolResultNone();
        }
        _active = false;
        _lastWorld = null;
        final ids = List<String>.from(_hitIds);
        _hitIds.clear();
        _stroke.clear();
        if (ids.isNotEmpty) {
          controller.removeElements(ids, description: '擦除元素');
          return const ToolResultConsumed();
        }
        return const ToolResultNone();
      default:
        return const ToolResultNone();
    }
  }

  /// 沿上一采样点 → 当前点线段采样命中元素。
  void _collectHits(Offset current, CanvasController controller) {
    final last = _lastWorld;
    _lastWorld = current;
    if (last == null) {
      return;
    }
    final segmentBounds = rectFromPoints(last, current).inflate(radius);
    final candidates = controller.queryElements(segmentBounds);
    if (candidates.isEmpty) {
      return;
    }
    final steps = ((current - last).distance / (radius / 2)).ceil().clamp(1, 64);
    for (var i = 0; i <= steps; i++) {
      final sample = Offset.lerp(last, current, i / steps)!;
      for (final element in candidates) {
        if (_hitIds.contains(element.id)) {
          continue;
        }
        if (controller.isLayerLocked(element.layerId)) {
          continue;
        }
        if (hitTestRegisteredElement(element, sample, radius)) {
          _hitIds.add(element.id);
        }
      }
    }
  }

  @override
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {
    if (_stroke.isEmpty) {
      return;
    }
    final path = Path()..moveTo(_stroke.first.dx, _stroke.first.dy);
    for (var i = 1; i < _stroke.length; i++) {
      path.lineTo(_stroke[i].dx, _stroke[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x66FF5252)
        ..strokeWidth = radius * 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      _stroke.last,
      radius,
      Paint()
        ..color = const Color(0x33FF5252)
        ..style = PaintingStyle.fill,
    );
  }
}
