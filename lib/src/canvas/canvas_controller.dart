import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../elements/canvas_element.dart';
import '../elements/element_registry.dart';
import '../elements/text_element.dart';
import '../infinite_canvas/canvas_event.dart';
import '../history/canvas_command.dart';
import '../history/commands/add_element_command.dart';
import '../history/commands/batch_command.dart';
import '../history/commands/move_element_command.dart';
import '../history/commands/remove_element_command.dart';
import '../history/commands/style_change_command.dart';
import '../history/commands/transform_command.dart';
import '../history/history_manager.dart';
import '../layers/canvas_layer.dart';
import '../layers/layer_manager.dart';
import '../serialization/canvas_serializer.dart';
import '../tools/arrow_tool.dart';
import '../tools/brush_settings.dart';
import '../tools/canvas_tool.dart';
import '../tools/ellipse_tool.dart';
import '../tools/eraser_tool.dart';
import '../tools/highlighter_tool.dart';
import '../tools/line_tool.dart';
import '../tools/pan_tool.dart';
import '../tools/pen_tool.dart';
import '../tools/rect_tool.dart';
import '../tools/select_tool.dart';
import '../tools/text_tool.dart';
import '../tools/tool_manager.dart';
import '../utils/uuid_generator.dart';
import 'canvas_state.dart';
import 'element_manager.dart';
import 'selection_manager.dart';

/// 元素更新命令类型。
enum UpdateCommandType { move, transform, style }

/// 核心画布控制器：元素 / 图层 / 选择 / 历史 / 工具的协调中枢。
///
/// 单一数据源为 [CanvasState]（不可变）；所有修改经过 [HistoryManager]
/// 记录为命令，支持精确撤销/重做。控制器为 ChangeNotifier，
/// 任何可视状态变化（含预览、框选、选择、活跃工具）都会通知监听者，
/// 渲染层据此按需重绘。
class CanvasController extends ChangeNotifier {
  CanvasController() {
    ElementRendererRegistry.ensureBuiltin();
    _toolManager.attach(this);
    _toolManager.registerAll(_builtinTools);
    _toolManager.setActiveTool(SelectTool.toolId);
    _toolManager.addListener(_onManagerChanged);
    _selectionManager.addListener(_onManagerChanged);
    _layerManager.addListener(_onManagerChanged);
  }

  CanvasState _state = CanvasState();
  final ElementManager _elementManager = ElementManager();
  final LayerManager _layerManager = LayerManager();
  final SelectionManager _selectionManager = SelectionManager();
  final HistoryManager _historyManager = HistoryManager();
  final ToolManager _toolManager = ToolManager();

  /// 可视修订号：任何通知都递增，供渲染层做脏标记比对。
  int _revision = 0;

  // ---- 预览 / 编辑态 ----

  CanvasElement? _previewElement;
  List<CanvasElement>? _previewElements;
  Rect? _marqueeRect;
  String? _editingElementId;
  Offset? _contextMenuWorldPoint;

  static List<CanvasTool> get _builtinTools => [
        SelectTool(),
        PenTool(),
        HighlighterTool(),
        LineTool(),
        RectTool(),
        EllipseTool(),
        ArrowTool(),
        TextTool(),
        EraserTool(),
        PanTool(),
      ];

  /// 当前画布状态。
  CanvasState get state => _state;

  /// 可视修订号。
  int get revision => _revision;

  /// 元素管理器（含空间索引）。
  ElementManager get elementManager => _elementManager;

  /// 图层管理器。
  LayerManager get layerManager => _layerManager;

  /// 选择管理器。
  SelectionManager get selectionManager => _selectionManager;

  /// 工具管理器。
  ToolManager get toolManager => _toolManager;

  // ================= 元素 CRUD =================

  /// 全部元素（渲染顺序）。
  List<CanvasElement> get elements => _state.sortedElements;

  /// 按 ID 取元素。
  CanvasElement? elementById(String id) => _state.elementById(id);

  /// 当前实时预览元素（拖拽中的临时形状）。
  CanvasElement? get previewElement => _previewElement;

  /// 多元素预览（移动中的选中元素副本）。
  List<CanvasElement>? get previewElements => _previewElements;

  /// 框选矩形（世界坐标，null 表示无框选）。
  Rect? get marqueeRect => _marqueeRect;

  /// 正在编辑的文本元素 ID。
  String? get editingElementId => _editingElementId;

  /// 正在编辑的文本元素。
  TextElement? get editingElement =>
      _state.elementById(_editingElementId ?? '') as TextElement?;

  /// 上下文菜单请求位置（世界坐标，null 表示无请求）。
  Offset? get contextMenuWorldPoint => _contextMenuWorldPoint;

  /// 添加元素（进入撤销栈）。
  ///
  /// zIndex 为 0（默认值）时自动分配为图层内最大 zIndex + 1，
  /// 使新元素默认置于顶层。
  void addElement(CanvasElement element, {bool recordHistory = true}) {
    var e = element;
    if (e.zIndex == 0) {
      final siblings = _state.elementsForLayer(e.layerId);
      if (siblings.isNotEmpty) {
        final maxZ = siblings.map((x) => x.zIndex).reduce(math.max);
        if (maxZ >= 0) {
          e = e.copyWith(zIndex: maxZ + 1);
        }
      }
    }
    if (recordHistory) {
      _executeCommand(AddElementCommand(e));
    } else {
      _applyState(_elementManager.add(_state, e), dirtyLayerId: e.layerId);
    }
  }

  /// 工具提交元素的统一入口（与 [addElement] 相同，语义更明确）。
  void commitElement(CanvasElement element) => addElement(element);

  /// 删除单个元素（进入撤销栈）。
  void removeElement(String id) {
    final element = _state.elementById(id);
    if (element == null || isLayerLocked(element.layerId)) {
      return;
    }
    _executeCommand(RemoveElementCommand(element));
  }

  /// 批量删除元素（原子撤销；跳过锁定图层中的元素）。
  void removeElements(Iterable<String> ids, {String description = '删除元素'}) {
    final commands = <CanvasCommand>[];
    for (final id in ids) {
      final element = _state.elementById(id);
      if (element != null && !isLayerLocked(element.layerId)) {
        commands.add(RemoveElementCommand(element));
      }
    }
    if (commands.isEmpty) {
      return;
    }
    _executeCommand(
      commands.length == 1
          ? commands.first
          : BatchCommand(commands, description: description),
    );
  }

  /// 更新元素（进入撤销栈）。
  void updateElement(
    String id,
    CanvasElement newElement, {
    UpdateCommandType commandType = UpdateCommandType.style,
  }) {
    final old = _state.elementById(id);
    if (old == null || old == newElement || isLayerLocked(old.layerId)) {
      return;
    }
    final CanvasCommand command;
    switch (commandType) {
      case UpdateCommandType.move:
        command = MoveElementCommand(elementId: id, before: old, after: newElement);
      case UpdateCommandType.transform:
        command =
            TransformCommand(elementId: id, before: old, after: newElement);
      case UpdateCommandType.style:
        command =
            StyleChangeCommand(elementId: id, before: old, after: newElement);
    }
    _executeCommand(command);
  }

  /// 按起点位置移动选中元素（用于拖拽 / 方向键微调）。
  void moveElements(Map<String, Offset> startPositions, Offset delta) {
    final commands = <CanvasCommand>[];
    for (final entry in startPositions.entries) {
      final element = _state.elementById(entry.key);
      if (element != null && !isLayerLocked(element.layerId)) {
        commands.add(MoveElementCommand(
          elementId: element.id,
          before: element,
          after: element.translate(delta),
        ));
      }
    }
    if (commands.isEmpty) {
      return;
    }
    _executeCommand(
      commands.length == 1
          ? commands.first
          : BatchCommand(commands, description: '移动元素'),
    );
  }

  /// 方向键微调选中元素。
  void nudgeSelection(Offset delta) {
    moveElements(
      {for (final e in selectedElements) e.id: e.bounds.topLeft},
      delta,
    );
  }

  /// 复制选中元素（新 ID，右下偏移 20）。
  void duplicateSelection() {
    final selected = selectedElements;
    if (selected.isEmpty) {
      return;
    }
    final clones = <CanvasElement>[];
    final newIds = <String>[];
    for (final element in selected) {
      final clone = element
          .copyWith(id: UuidGenerator.generate())
          .translate(const Offset(20, 20));
      clones.add(clone);
      newIds.add(clone.id);
    }
    _executeCommand(
      clones.length == 1
          ? AddElementCommand(clones.first)
          : BatchCommand(
              [for (final c in clones) AddElementCommand(c)],
              description: '复制元素',
            ),
    );
    setSelection(newIds);
  }

  /// 置顶选中元素（同层内）。
  void bringToFront() => _applyZOrder(1);

  /// 置底选中元素（同层内）。
  void sendToBack() => _applyZOrder(-1);

  void _applyZOrder(int direction) {
    final selected = selectedElements;
    if (selected.isEmpty) {
      return;
    }
    final commands = <CanvasCommand>[];
    for (final element in selected) {
      final siblings = _state.elementsForLayer(element.layerId);
      if (siblings.isEmpty) {
        continue;
      }
      var targetZ = direction > 0
          ? siblings.map((e) => e.zIndex).reduce(math.max) + 1
          : siblings.map((e) => e.zIndex).reduce(math.min) - 1;
      if (targetZ == element.zIndex) {
        targetZ = element.zIndex + direction;
      }
      commands.add(StyleChangeCommand(
        elementId: element.id,
        before: element,
        after: element.copyWith(zIndex: targetZ),
      ));
    }
    if (commands.isNotEmpty) {
      _executeCommand(BatchCommand(commands, description: direction > 0 ? '置于顶层' : '置于底层'));
    }
  }

  /// 清空画布（原子撤销）。
  void clear() {
    final elements = _state.elements.values.toList();
    if (elements.isEmpty) {
      return;
    }
    _executeCommand(BatchCommand(
      [for (final e in elements) RemoveElementCommand(e)],
      description: '清空画布',
    ));
  }

  // ================= 命中测试 / 查询 =================

  /// 顶层命中测试（后绘制的优先；锁定图层元素可选中但不可编辑）。
  CanvasElement? hitTestElement(Offset worldPoint, {double tolerance = 5.0}) {
    final ordered = _state.sortedElements.reversed;
    for (final element in ordered) {
      if (!element.visible) {
        continue;
      }
      if (hitTestRegisteredElement(element, worldPoint, tolerance)) {
        return element;
      }
    }
    return null;
  }

  /// 查询与矩形相交的可见元素。
  List<CanvasElement> queryElements(Rect rect, {double margin = 0}) =>
      _elementManager.queryVisible(_state, rect, margin: margin);

  /// 全部元素内容包围盒（无元素时 null）。
  Rect? get contentBounds => _elementManager.contentBounds(_state);

  // ================= 选择 =================

  /// 当前选中元素。
  List<CanvasElement> get selectedElements =>
      _selectionManager.getSelectedElements(_state.sortedElements);

  /// 是否选中。
  bool isSelected(String id) => _selectionManager.isSelected(id);

  /// 选中单个元素。
  void select(String? id, {bool addToSelection = false}) {
    if (id == null) {
      deselectAll();
      return;
    }
    _selectionManager.select(id, addToSelection: addToSelection);
  }

  /// 框选。
  void selectInRect(Rect worldRect) =>
      _selectionManager.selectInRect(worldRect, _state.sortedElements);

  /// 全选。
  void selectAll() => _selectionManager.selectAll(_state.sortedElements);

  /// 取消全选。
  void deselectAll() => _selectionManager.deselectAll();

  /// 设置选择集合。
  void setSelection(Iterable<String> ids) => _selectionManager.setSelection(ids);

  /// 设置框选矩形（SelectTool 使用）。
  set marqueeRect(Rect? rect) {
    if (_marqueeRect == rect) {
      return;
    }
    _marqueeRect = rect;
    _notify();
  }

  /// 设置单元素预览。
  void setPreviewElement(CanvasElement? element) {
    if (_previewElement == element) {
      return;
    }
    _previewElement = element;
    _notify();
  }

  /// 设置多元素预览。
  void setPreviewElements(List<CanvasElement>? elements) {
    _previewElements = elements == null ? null : List.of(elements);
    _notify();
  }

  /// 清除多元素预览。
  void clearPreviewElements() {
    if (_previewElements == null) {
      return;
    }
    _previewElements = null;
    _notify();
  }

  /// 通知预览变化（工具在未换预览对象时调用，触发重绘）。
  void markPreviewDirty() => _notify();

  // ================= 撤销 / 重做 =================

  bool get canUndo => _historyManager.canUndo;

  bool get canRedo => _historyManager.canRedo;

  void undo() {
    final next = _historyManager.undo(_state);
    if (!identical(next, _state)) {
      _applyState(next);
    }
  }

  void redo() {
    final next = _historyManager.redo(_state);
    if (!identical(next, _state)) {
      _applyState(next);
    }
  }

  // ================= 工具 =================

  /// 当前活跃工具。
  CanvasTool? get currentTool => _toolManager.activeTool;

  /// 切换工具。
  void setTool(String toolId) => _toolManager.setActiveTool(toolId);

  /// 当前画笔配置。
  BrushSettings get brushSettings => _toolManager.brushSettings;

  /// 更新画笔配置。
  void updateBrushSettings(BrushSettings settings) =>
      _toolManager.updateBrushSettings(settings);

  /// 分发画布事件到当前工具。
  ToolResult handleEvent(CanvasEvent event) =>
      _toolManager.dispatch(event, this);

  // ================= 图层 =================

  /// 全部图层。
  List<CanvasLayer> get layers => _state.layers;

  /// 当前活跃图层。
  CanvasLayer? get activeLayer => _layerManager.activeLayerOf(_state);

  /// 当前活跃图层 ID（新元素归属）。
  String get activeLayerId =>
      activeLayer?.id ?? (_state.layers.isEmpty ? '' : _state.layers.first.id);

  /// 活跃图层是否锁定。
  bool get isActiveLayerLocked => activeLayer?.isLocked ?? false;

  /// 图层是否锁定。
  bool isLayerLocked(String layerId) =>
      _state.layerById(layerId)?.isLocked ?? false;

  void addLayer({String? name}) =>
      _applyState(_layerManager.addLayer(_state, name: name));

  void removeLayer(String id) => _applyState(_layerManager.removeLayer(_state, id));

  void setActiveLayer(String id) => _layerManager.setActiveLayer(id);

  void toggleLayerVisibility(String id) =>
      _applyState(_layerManager.toggleVisibility(_state, id), dirtyLayerId: id);

  void toggleLayerLock(String id) =>
      _applyState(_layerManager.toggleLock(_state, id));

  void setLayerOpacity(String id, double opacity) =>
      _applyState(_layerManager.setOpacity(_state, id, opacity), dirtyLayerId: id);

  void renameLayer(String id, String name) =>
      _applyState(_layerManager.rename(_state, id, name));

  void reorderLayer(int oldIndex, int newIndex) =>
      _applyState(_layerManager.reorder(_state, oldIndex, newIndex));

  void mergeLayerDown(String id) =>
      _applyState(_layerManager.mergeDown(_state, id), dirtyLayerId: id);

  // ================= 文本编辑 =================

  /// 进入文本编辑态（Widget 层弹起输入框）。
  void beginTextEdit(String elementId) {
    _editingElementId = elementId;
    _notify();
  }

  /// 提交文本修改。
  void commitTextEdit(String newText) {
    final element = editingElement;
    final id = _editingElementId;
    _editingElementId = null;
    if (element != null && id != null && newText != element.text) {
      _executeCommand(StyleChangeCommand(
        elementId: id,
        before: element,
        after: element.copyWith(text: newText),
      ));
    } else {
      _notify();
    }
  }

  /// 取消文本编辑。
  void cancelTextEdit() {
    if (_editingElementId == null) {
      return;
    }
    _editingElementId = null;
    _notify();
  }

  // ================= 上下文菜单 =================

  /// 请求上下文菜单（SelectTool 长按触发）。
  void requestContextMenu(Offset worldPoint) {
    _contextMenuWorldPoint = worldPoint;
    _notify();
  }

  /// 关闭上下文菜单请求。
  void clearContextMenu() {
    if (_contextMenuWorldPoint == null) {
      return;
    }
    _contextMenuWorldPoint = null;
    _notify();
  }

  // ================= 序列化 =================

  Map<String, dynamic> toJson() => CanvasSerializer.toJson(this);

  void fromJson(Map<String, dynamic> json) =>
      CanvasSerializer.fromJson(json, this);

  /// 直接加载文档状态（清空历史与选择）。
  void loadDocument(CanvasState newState) {
    _state = newState;
    _historyManager.clear();
    _selectionManager.reset();
    _previewElement = null;
    _previewElements = null;
    _marqueeRect = null;
    _editingElementId = null;
    _elementManager.spatialIndex.markDirty();
    for (final layer in _state.layers) {
      layer.markDirty();
    }
    _notify();
  }

  // ================= 内部 =================

  void _executeCommand(CanvasCommand command) {
    final next = _historyManager.execute(command, _state);
    _applyState(next, dirtyLayerIds: _commandLayerIds(command));
  }

  List<String> _commandLayerIds(CanvasCommand command) {
    if (command is BatchCommand) {
      return {
        for (final c in command.commands) ..._commandLayerIds(c),
      }.toList();
    }
    if (command is AddElementCommand) {
      return [command.element.layerId];
    }
    if (command is RemoveElementCommand) {
      return [command.element.layerId];
    }
    if (command is ElementSwapCommand) {
      return [command.before.layerId];
    }
    return const [];
  }

  void _applyState(
    CanvasState next, {
    String? dirtyLayerId,
    List<String>? dirtyLayerIds,
  }) {
    if (identical(next, _state)) {
      return;
    }
    _state = next;
    _elementManager.spatialIndex.markDirty();
    final dirtyIds = <String>{
      ?dirtyLayerId,
      ...?dirtyLayerIds,
    };
    for (final id in dirtyIds) {
      _state.layerById(id)?.markDirty();
    }
    _notify();
  }

  void _onManagerChanged() => _notify();

  void _notify() {
    _revision++;
    notifyListeners();
  }
}
