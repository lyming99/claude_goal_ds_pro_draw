
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../canvas/canvas_controller.dart';
import '../elements/canvas_element.dart';
import '../elements/text_element.dart';
import '../infinite_canvas/canvas_event.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../rendering/selection_renderer.dart';
import 'canvas_tool.dart';

/// 选择工具的内部模式。
enum _SelectMode { idle, marquee, moving, resizing }

/// 选择工具：点选 / 框选 / 移动 / 8 向缩放。
class SelectTool extends CanvasTool {
  static const String toolId = 'select';

  @override
  String get id => toolId;

  /// 屏幕位移阈值（小于视为点击，不触发移动提交）。
  static const double _tapSlopPx = 4.0;

  _SelectMode _mode = _SelectMode.idle;

  Offset _downWorld = Offset.zero;
  Offset _downScreen = Offset.zero;

  /// 移动起点（元素 ID → 原始位置）。
  Map<String, Offset> _moveStartPositions = {};

  /// 缩放状态。
  SelectionHandlePosition? _activeHandle;
  Rect _resizeStartBounds = Rect.zero;
  CanvasElement? _resizeElement;

  @override
  String get name => '选择';

  @override
  IconData get icon => Icons.near_me_outlined;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) {
    switch (event) {
      case CanvasPointerDownEvent():
        return _onPointerDown(event, controller);
      case CanvasPointerMoveEvent():
        return _onPointerMove(event, controller);
      case CanvasPointerUpEvent():
        return _onPointerUp(event, controller);
      case CanvasDoubleTapEvent():
        return _onDoubleTap(event, controller);
      case CanvasLongPressEvent():
        controller.requestContextMenu(event.worldPoint);
        return const ToolResultConsumed();
      case CanvasKeyEvent():
        return _onKeyEvent(event, controller);
      default:
        return const ToolResultNone();
    }
  }

  ToolResult _onPointerDown(
    CanvasPointerDownEvent event,
    CanvasController controller,
  ) {
    _downWorld = event.worldPoint;
    _downScreen = event.screenPoint;
    final selected = controller.selectedElements;

    // 单选且有手柄命中 → 缩放。
    if (selected.length == 1) {
      final element = selected.first;
      final screenRect =
          SelectionRenderer.worldToScreen(element.bounds, event.transform);
      final handle = SelectionRenderer.hitHandle(event.screenPoint, screenRect);
      if (handle != null) {
        _mode = _SelectMode.resizing;
        _activeHandle = handle;
        _resizeStartBounds = element.bounds;
        _resizeElement = element;
        return const ToolResultConsumed();
      }
    }

    final hit = controller.hitTestElement(event.worldPoint);
    if (hit != null) {
      if (!controller.isSelected(hit.id)) {
        controller.select(hit.id);
      }
      _mode = _SelectMode.moving;
      _moveStartPositions = {
        for (final element in controller.selectedElements)
          element.id: element.bounds.topLeft,
      };
      return const ToolResultConsumed();
    }

    // 空白处：开始框选。
    _mode = _SelectMode.marquee;
    controller.marqueeRect = Rect.fromPoints(_downWorld, _downWorld);
    return const ToolResultConsumed();
  }

  ToolResult _onPointerMove(
    CanvasPointerMoveEvent event,
    CanvasController controller,
  ) {
    switch (_mode) {
      case _SelectMode.marquee:
        controller.marqueeRect = Rect.fromPoints(_downWorld, event.worldPoint);
        return const ToolResultConsumed();
      case _SelectMode.moving:
        final delta = event.worldPoint - _downWorld;
        final previews = <CanvasElement>[
          for (final element in controller.selectedElements)
            element.translate(delta),
        ];
        controller.setPreviewElements(previews);
        return const ToolResultConsumed();
      case _SelectMode.resizing:
        return _resizeTo(event, controller);
      case _SelectMode.idle:
        return const ToolResultNone();
    }
  }

  ToolResult _resizeTo(
    CanvasPointerMoveEvent event,
    CanvasController controller,
  ) {
    final element = _resizeElement;
    final handle = _activeHandle;
    if (element == null || handle == null) {
      return const ToolResultNone();
    }
    final anchor = SelectionRenderer.anchorFor(handle, _resizeStartBounds);
    final minSize = 2.0 / event.transform.scale;
    final newBounds = SelectionRenderer.resizedBounds(
      handle,
      _resizeStartBounds,
      event.worldPoint,
      minSize,
    );
    var factorX = newBounds.width / _resizeStartBounds.width;
    var factorY = newBounds.height / _resizeStartBounds.height;
    if (event.shiftPressed &&
        (handle == SelectionHandlePosition.topLeft ||
            handle == SelectionHandlePosition.topRight ||
            handle == SelectionHandlePosition.bottomLeft ||
            handle == SelectionHandlePosition.bottomRight)) {
      // Shift + 角手柄 → 等比缩放。
      final factor = factorX.abs() > factorY.abs() ? factorX : factorY;
      factorX = factor;
      factorY = factor;
    }
    if (!factorX.isFinite || !factorY.isFinite) {
      return const ToolResultConsumed();
    }
    final preview =
        element.scaleElement(factorX, factorY: factorY, pivot: anchor);
    controller.setPreviewElement(preview);
    return const ToolResultConsumed();
  }

  ToolResult _onPointerUp(
    CanvasPointerUpEvent event,
    CanvasController controller,
  ) {
    final mode = _mode;
    _mode = _SelectMode.idle;
    switch (mode) {
      case _SelectMode.marquee:
        final rect = controller.marqueeRect;
        controller.marqueeRect = null;
        if (rect != null && rect.width > 0 && rect.height > 0) {
          controller.selectInRect(rect);
        } else {
          controller.deselectAll();
        }
        return const ToolResultConsumed();
      case _SelectMode.moving:
        final delta = event.worldPoint - _downWorld;
        final screenDistance = (event.screenPoint - _downScreen).distance;
        controller.clearPreviewElements();
        if (screenDistance > _tapSlopPx && delta != Offset.zero) {
          controller.moveElements(_moveStartPositions, delta);
        }
        _moveStartPositions = {};
        return const ToolResultConsumed();
      case _SelectMode.resizing:
        final preview = controller.previewElement;
        final element = _resizeElement;
        controller.setPreviewElement(null);
        _resizeElement = null;
        _activeHandle = null;
        if (preview != null && element != null && preview != element) {
          controller.updateElement(
            element.id,
            preview,
            commandType: UpdateCommandType.transform,
          );
        }
        return const ToolResultConsumed();
      case _SelectMode.idle:
        return const ToolResultNone();
    }
  }

  ToolResult _onDoubleTap(
    CanvasDoubleTapEvent event,
    CanvasController controller,
  ) {
    final hit = controller.hitTestElement(event.worldPoint);
    if (hit is TextElement) {
      controller.beginTextEdit(hit.id);
      return const ToolResultConsumed();
    }
    return const ToolResultNone();
  }

  ToolResult _onKeyEvent(CanvasKeyEvent event, CanvasController controller) {
    if (!event.isKeyDown || controller.selectedElements.isEmpty) {
      return const ToolResultNone();
    }
    final step = event.shiftPressed ? 10.0 : 1.0;
    final worldStep = step / event.transform.scale;
    Offset delta;
    if (event.key == LogicalKeyboardKey.arrowUp) {
      delta = Offset(0, -worldStep);
    } else if (event.key == LogicalKeyboardKey.arrowDown) {
      delta = Offset(0, worldStep);
    } else if (event.key == LogicalKeyboardKey.arrowLeft) {
      delta = Offset(-worldStep, 0);
    } else if (event.key == LogicalKeyboardKey.arrowRight) {
      delta = Offset(worldStep, 0);
    } else {
      return const ToolResultNone();
    }
    controller.nudgeSelection(delta);
    return const ToolResultConsumed();
  }

  @override
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {
    // 预览元素与框选矩形由画布主渲染器统一绘制；
    // 本工具无额外预览（移动/缩放的半透明副本见 previewElements）。
  }
}
