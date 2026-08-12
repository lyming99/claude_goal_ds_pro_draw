import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../elements/canvas_element.dart';

/// 选择管理器：维护当前选中元素 ID 集合。
class SelectionManager extends ChangeNotifier {
  final Set<String> _selectedIds = {};

  /// 当前选中元素 ID（不可修改视图）。
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);

  /// 是否有选中元素。
  bool get hasSelection => _selectedIds.isNotEmpty;

  /// 选中数量。
  int get count => _selectedIds.length;

  /// 是否选中指定元素。
  bool isSelected(String id) => _selectedIds.contains(id);

  /// 选中单个元素（[addToSelection] 为 true 时叠加）。
  void select(String id, {bool addToSelection = false}) {
    if (!addToSelection) {
      _selectedIds.clear();
    }
    _selectedIds.add(id);
    notifyListeners();
  }

  /// 框选：替换选择为完全包含在 [worldRect] 内的元素。
  void selectInRect(Rect worldRect, List<CanvasElement> elements) {
    _selectedIds.clear();
    for (final element in elements) {
      if (element.visible && worldRect.contains(element.bounds.topLeft) &&
          worldRect.contains(element.bounds.bottomRight)) {
        _selectedIds.add(element.id);
      }
    }
    notifyListeners();
  }

  /// 全选。
  void selectAll(List<CanvasElement> elements) {
    _selectedIds.clear();
    for (final element in elements) {
      if (element.visible) {
        _selectedIds.add(element.id);
      }
    }
    notifyListeners();
  }

  /// 取消全选。
  void deselectAll() {
    if (_selectedIds.isEmpty) {
      return;
    }
    _selectedIds.clear();
    notifyListeners();
  }

  /// 从选择中移除。
  void removeFromSelection(String id) {
    if (_selectedIds.remove(id)) {
      notifyListeners();
    }
  }

  /// 直接设置选择集合（替换）。
  void setSelection(Iterable<String> ids) {
    _selectedIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
  }

  /// 取选中元素（按传入列表过滤）。
  List<CanvasElement> getSelectedElements(List<CanvasElement> all) => [
        for (final element in all)
          if (_selectedIds.contains(element.id)) element,
      ];

  /// 清空选择（不通知，用于文档重建等场景）。
  void reset() {
    _selectedIds.clear();
  }
}
