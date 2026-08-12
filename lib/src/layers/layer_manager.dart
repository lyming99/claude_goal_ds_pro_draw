import 'package:flutter/foundation.dart';

import '../canvas/canvas_state.dart';
import '../utils/uuid_generator.dart';
import 'canvas_layer.dart';

/// 图层管理器：图层配置的状态转换（返回新 [CanvasState]）+
/// 活跃图层选择（ChangeNotifier）。
///
/// 图层操作不进入撤销栈（与 SPEC D3 一致），元素归属以
/// `CanvasElement.layerId` 为准。
class LayerManager extends ChangeNotifier {
  String? _activeLayerId;

  /// 当前活跃图层 ID（新元素归属图层）。
  String? get activeLayerId => _activeLayerId;

  /// 取当前状态的活跃图层；未设置时自动落在第一层。
  CanvasLayer? activeLayerOf(CanvasState state) {
    final explicit = state.layerById(_activeLayerId ?? '');
    if (explicit != null) {
      return explicit;
    }
    return state.layers.isEmpty ? null : state.layers.first;
  }

  /// 设置活跃图层。
  void setActiveLayer(String id) {
    if (_activeLayerId == id) {
      return;
    }
    _activeLayerId = id;
    notifyListeners();
  }

  /// 新增图层并设为活跃。
  CanvasState addLayer(CanvasState state, {String? name}) {
    final layer = CanvasLayer(id: UuidGenerator.generate(), name: name ?? '图层 ${state.layers.length + 1}');
    final layers = [...state.layers, layer];
    _activeLayerId = layer.id;
    notifyListeners();
    return state.withLayers(layers);
  }

  /// 移除图层（连同其中的元素）。
  CanvasState removeLayer(CanvasState state, String id) {
    final layers = [
      for (final layer in state.layers)
        if (layer.id != id) layer,
    ];
    if (layers.length == state.layers.length) {
      return state; // 不存在
    }
    if (layers.isEmpty) {
      // 不允许 0 图层：保留一个默认层。
      final fallback = CanvasLayer(
        id: UuidGenerator.generate(),
        name: '图层 1',
      );
      layers.add(fallback);
    }
    var next = state.withLayers(layers);
    for (final element in state.elements.values) {
      if (element.layerId == id) {
        next = next.withoutElement(element.id);
      }
    }
    if (_activeLayerId == id) {
      _activeLayerId = layers.first.id;
      notifyListeners();
    }
    return next;
  }

  /// 切换可见性。
  CanvasState toggleVisibility(CanvasState state, String id) {
    final layer = state.layerById(id);
    if (layer == null) {
      return state;
    }
    return state.withLayers([
      for (final l in state.layers)
        l.id == id ? l.copyWith(isVisible: !l.isVisible) : l,
    ]);
  }

  /// 切换锁定。
  CanvasState toggleLock(CanvasState state, String id) {
    final layer = state.layerById(id);
    if (layer == null) {
      return state;
    }
    return state.withLayers([
      for (final l in state.layers)
        l.id == id ? l.copyWith(isLocked: !l.isLocked) : l,
    ]);
  }

  /// 设置图层透明度。
  CanvasState setOpacity(CanvasState state, String id, double opacity) {
    return state.withLayers([
      for (final l in state.layers)
        l.id == id ? l.copyWith(opacity: opacity.clamp(0.0, 1.0)) : l,
    ]);
  }

  /// 重命名图层。
  CanvasState rename(CanvasState state, String id, String name) {
    return state.withLayers([
      for (final l in state.layers)
        l.id == id ? l.copyWith(name: name) : l,
    ]);
  }

  /// 调整图层顺序。
  CanvasState reorder(CanvasState state, int oldIndex, int newIndex) {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= state.layers.length) {
      return state;
    }
    final layers = [...state.layers];
    final layer = layers.removeAt(oldIndex);
    var target = newIndex;
    if (target > oldIndex) {
      target -= 1; // 移除后索引平移
    }
    target = target.clamp(0, layers.length);
    layers.insert(target, layer);
    return state.withLayers(layers);
  }

  /// 向下合并：将图层元素并入下一层，并删除本层。
  CanvasState mergeDown(CanvasState state, String id) {
    final index = state.layers.indexWhere((l) => l.id == id);
    if (index <= 0) {
      return state; // 底层无法合并
    }
    final targetLayer = state.layers[index - 1];
    var next = state;
    for (final element in state.elements.values) {
      if (element.layerId == id) {
        next = next.withElement(element.copyWith(layerId: targetLayer.id));
      }
    }
    final layers = [
      for (final l in state.layers)
        if (l.id != id) l,
    ];
    next = next.withLayers(layers);
    if (_activeLayerId == id) {
      _activeLayerId = targetLayer.id;
      notifyListeners();
    }
    return next;
  }
}
