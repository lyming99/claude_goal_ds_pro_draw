import 'dart:ui';

import '../elements/canvas_element.dart';
import '../layers/canvas_layer.dart';
import '../utils/uuid_generator.dart';

/// 画布全局状态（不可变）：唯一数据源。
///
/// 所有修改通过 with* 方法返回新实例并递增 [revision]，
/// 供渲染层做脏标记比对。图层实例在元素变更时保持引用不变，
/// 以保证离屏缓存可用（缓存失效由图层自身 [CanvasLayer.markDirty] 标记）。
class CanvasState {
  CanvasState({
    Map<String, CanvasElement>? elements,
    List<CanvasLayer>? layers,
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.revision = 0,
  })  : _elements = elements ?? {},
        _layers = List<CanvasLayer>.from(layers ?? [CanvasState.defaultLayer()]);

  final Map<String, CanvasElement> _elements;
  final List<CanvasLayer> _layers;

  /// 画布背景色。
  final Color backgroundColor;

  /// 状态修订号：每次状态变化递增。
  final int revision;

  /// 创建默认图层。
  static CanvasLayer defaultLayer() =>
      CanvasLayer(id: UuidGenerator.generate(), name: '图层 1');

  /// 全部元素（不可修改视图，键为元素 ID）。
  Map<String, CanvasElement> get elements => Map.unmodifiable(_elements);

  /// 全部图层（不可修改视图，列表顺序即渲染顺序）。
  List<CanvasLayer> get layers => List.unmodifiable(_layers);

  /// 按 ID 取元素。
  CanvasElement? elementById(String id) => _elements[id];

  /// 按 ID 取图层。
  CanvasLayer? layerById(String id) {
    for (final layer in _layers) {
      if (layer.id == id) {
        return layer;
      }
    }
    return null;
  }

  /// 某图层的全部元素（按 zIndex 升序）。
  List<CanvasElement> elementsForLayer(String layerId) {
    final result = [
      for (final e in _elements.values)
        if (e.layerId == layerId) e
    ]..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    return result;
  }

  /// 全部元素按渲染顺序（图层顺序 → 图层内 zIndex）。
  List<CanvasElement> get sortedElements {
    final result = <CanvasElement>[];
    for (final layer in _layers) {
      result.addAll(elementsForLayer(layer.id));
    }
    return result;
  }

  /// 新增或替换元素（返回新状态，修订号 +1）。
  CanvasState withElement(CanvasElement element) {
    final next = Map<String, CanvasElement>.from(_elements);
    next[element.id] = element;
    return copyWith(elements: next);
  }

  /// 移除元素（返回新状态，修订号 +1）。
  CanvasState withoutElement(String id) {
    if (!_elements.containsKey(id)) {
      return this;
    }
    final next = Map<String, CanvasElement>.from(_elements);
    next.remove(id);
    return copyWith(elements: next);
  }

  /// 替换图层列表（返回新状态，修订号 +1）。
  CanvasState withLayers(List<CanvasLayer> layers) =>
      copyWith(layers: layers);

  /// 修改背景色（返回新状态，修订号 +1）。
  CanvasState withBackgroundColor(Color color) =>
      copyWith(backgroundColor: color);

  /// 通用拷贝（修订号 +1）。
  CanvasState copyWith({
    Map<String, CanvasElement>? elements,
    List<CanvasLayer>? layers,
    Color? backgroundColor,
  }) =>
      CanvasState(
        elements: elements ?? _elements,
        layers: layers ?? _layers,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        revision: revision + 1,
      );
}
