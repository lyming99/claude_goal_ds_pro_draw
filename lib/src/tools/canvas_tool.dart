
import 'package:flutter/widgets.dart';

import '../canvas/canvas_controller.dart';
import '../canvas/paint_style.dart';
import '../elements/canvas_element.dart';
import '../infinite_canvas/canvas_event.dart';
import '../infinite_canvas/canvas_transform.dart';

/// 绘制工具抽象（策略模式）。
///
/// 自定义工具：继承 [CanvasTool]，实现 [handleEvent] 处理画布事件、
/// [paintPreview] 绘制拖拽中的实时预览，然后通过
/// [ToolManager.registerTool] 注册。
abstract class CanvasTool {
  /// 工具唯一标识。
  String get id;

  /// 工具名称。
  String get name;

  /// 工具栏图标。
  IconData get icon;

  /// 工具激活时回调。
  void onActivate(CanvasController controller) {}

  /// 工具停用时回调。
  void onDeactivate(CanvasController controller) {}

  /// 处理画布事件，返回处理结果。
  ToolResult handleEvent(CanvasEvent event, CanvasController controller);

  /// 绘制实时预览（画布已应用视图变换，在世界坐标系中绘制）。
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {}

  /// 是否由手势层接管（如 PanTool）：true 时工具不接收指针事件，
  /// 单指拖拽直接平移画布。
  bool get consumesViewGestures => false;

  @override
  String toString() => '$name($id)';
}

/// 工具处理结果（sealed class）。
sealed class ToolResult {
  const ToolResult();

  /// 事件是否已被工具消费（false 时手势层回退为画布平移）。
  bool get isConsumed => true;
}

/// 无操作（未消费，触发画布平移回退）。
class ToolResultNone extends ToolResult {
  const ToolResultNone();

  @override
  bool get isConsumed => false;
}

/// 产生新元素（由 ToolManager 统一提交进撤销栈）。
class ToolResultElement extends ToolResult {
  const ToolResultElement(this.element);

  /// 待提交的元素。
  final CanvasElement element;
}

/// 实时预览（更新控制器的 previewElement）。
class ToolResultPreview extends ToolResult {
  const ToolResultPreview(this.preview);

  /// 预览元素。
  final CanvasElement preview;
}

/// 事件已消费（无副作用）。
class ToolResultConsumed extends ToolResult {
  const ToolResultConsumed();
}

/// 选择操作（更新控制器的选择集合）。
class ToolResultSelect extends ToolResult {
  const ToolResultSelect(this.selectedIds);

  /// 选中的元素 ID 集合。
  final Set<String> selectedIds;
}

/// 拖拽成形状工具的公共基类：管理拖拽生命周期与预览绘制。
///
/// 子类实现 [buildElement]（松手时构造元素）与 [paintShape]（预览绘制）。
abstract class DragShapeTool extends CanvasTool {
  Offset? _start;
  Offset? _current;
  bool _shiftPressed = false;

  /// 拖拽开始时捕获的画刷样式（见 [onDragStart]）。
  PaintStyle? brushStyle;

  /// 拖拽开始时捕获的元素透明度。
  double brushOpacity = 1.0;

  /// 拖拽开始时捕获的目标图层。
  String layerId = '';

  /// 当前拖拽起点（世界坐标，预览用）。
  Offset? get startPoint => _start;

  /// 当前拖拽终点（世界坐标，预览用）。
  Offset? get currentPoint => _current;

  /// Shift 是否按住（约束形状用）。
  bool get shiftPressed => _shiftPressed;

  @override
  ToolResult handleEvent(CanvasEvent event, CanvasController controller) {
    switch (event) {
      case CanvasPointerDownEvent():
        if (controller.isActiveLayerLocked) {
          return const ToolResultConsumed();
        }
        _start = event.worldPoint;
        _current = event.worldPoint;
        _shiftPressed = event.shiftPressed;
        onDragStart(controller);
        return const ToolResultConsumed();
      case CanvasPointerMoveEvent():
        if (_start == null) {
          return const ToolResultNone();
        }
        _current = event.worldPoint;
        _shiftPressed = event.shiftPressed;
        onDragUpdate(controller);
        return const ToolResultConsumed();
      case CanvasPointerUpEvent():
        if (_start == null) {
          return const ToolResultNone();
        }
        final start = _start!;
        final current = _current ?? start;
        _start = null;
        _current = null;
        final element = buildElement(start, current, controller);
        return element == null
            ? const ToolResultNone()
            : ToolResultElement(element);
      default:
        return const ToolResultNone();
    }
  }

  /// 拖拽开始回调：默认捕获画刷配置与目标图层。
  void onDragStart(CanvasController controller) {
    final brush = controller.brushSettings;
    brushStyle = PaintStyle(color: brush.color, strokeWidth: brush.width);
    brushOpacity = brush.opacity;
    layerId = controller.activeLayerId;
  }

  /// 拖拽更新回调（子类可覆写）。
  void onDragUpdate(CanvasController controller) {}

  /// 构造最终元素；尺寸过小应返回 null（放弃本次绘制）。
  CanvasElement? buildElement(
    Offset start,
    Offset end,
    CanvasController controller,
  );

  /// 绘制拖拽预览形状。
  void paintShape(Canvas canvas, Offset start, Offset end);

  /// 最小有效尺寸（世界坐标单位）。
  double get minSize => 2.0;

  /// 判断拖拽是否达到最小有效尺寸。
  bool isTooSmall(Offset start, Offset end) =>
      (end - start).distance < minSize;

  @override
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {
    final start = _start;
    final current = _current;
    if (start == null || current == null) {
      return;
    }
    paintShape(canvas, start, current);
  }

  /// Shift 约束：正方形（矩形/椭圆）或 45° 角度吸附（直线/箭头）。
  Offset constrainedEnd(Offset start, Offset end, {bool angleSnap = false}) {
    if (!_shiftPressed) {
      return end;
    }
    final delta = end - start;
    if (angleSnap) {
      // 吸附到最近的 45° 方向。
      const step = 3.141592653589793 / 4;
      final angle = (delta.direction / step).round() * step;
      return start + Offset.fromDirection(angle, delta.distance);
    }
    final side = delta.dx.abs() < delta.dy.abs() ? delta.dx.abs() : delta.dy.abs();
    final signX = delta.dx.sign == 0 ? 1.0 : delta.dx.sign;
    final signY = delta.dy.sign == 0 ? 1.0 : delta.dy.sign;
    return start + Offset(side * signX, side * signY);
  }
}
