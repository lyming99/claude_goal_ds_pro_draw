import 'package:flutter/foundation.dart';

import '../canvas/canvas_controller.dart';
import '../infinite_canvas/canvas_event.dart';
import 'brush_settings.dart';
import 'canvas_tool.dart';

/// 工具管理器：工具注册、激活切换与事件分发。
class ToolManager extends ChangeNotifier {
  final Map<String, CanvasTool> _tools = {};
  CanvasTool? _activeTool;
  CanvasController? _controller;
  BrushSettings _brushSettings = const BrushSettings();

  /// 绑定画布控制器（由 CanvasController 构造时调用）。
  void attach(CanvasController controller) {
    _controller = controller;
  }

  /// 注册工具（同 ID 覆盖）。
  void registerTool(CanvasTool tool) {
    _tools[tool.id] = tool;
    notifyListeners();
  }

  /// 批量注册。
  void registerAll(Iterable<CanvasTool> tools) {
    for (final tool in tools) {
      _tools[tool.id] = tool;
    }
    notifyListeners();
  }

  /// 切换活跃工具。
  void setActiveTool(String toolId) {
    final tool = _tools[toolId];
    final controller = _controller;
    if (tool == null || controller == null) {
      return;
    }
    if (identical(tool, _activeTool)) {
      return;
    }
    _activeTool?.onDeactivate(controller);
    _activeTool = tool;
    tool.onActivate(controller);
    notifyListeners();
  }

  /// 当前活跃工具。
  CanvasTool? get activeTool => _activeTool;

  /// 全部已注册工具（注册顺序）。
  List<CanvasTool> get tools => List.unmodifiable(_tools.values);

  /// 按 ID 取工具。
  CanvasTool? toolById(String id) => _tools[id];

  /// 将事件分发到当前活跃工具，并处理返回的 ToolResult。
  ToolResult dispatch(CanvasEvent event, CanvasController controller) {
    final tool = _activeTool;
    if (tool == null) {
      return const ToolResultNone();
    }
    final result = tool.handleEvent(event, controller);
    switch (result) {
      case ToolResultElement(:final element):
        controller.commitElement(element);
      case ToolResultPreview(:final preview):
        controller.setPreviewElement(preview);
      case ToolResultSelect(:final selectedIds):
        controller.setSelection(selectedIds);
      default:
        break;
    }
    return result;
  }

  /// 当前画笔配置。
  BrushSettings get brushSettings => _brushSettings;

  /// 更新画笔配置。
  void updateBrushSettings(BrushSettings settings) {
    if (_brushSettings == settings) {
      return;
    }
    _brushSettings = settings;
    notifyListeners();
  }
}
