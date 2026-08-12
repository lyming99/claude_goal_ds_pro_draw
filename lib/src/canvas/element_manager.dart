import 'dart:ui';

import '../elements/canvas_element.dart';
import '../rendering/viewport_culling.dart';
import 'canvas_state.dart';
import 'spatial_index.dart';

/// 元素管理器：元素 CRUD 状态转换 + 空间索引 + 内容边界缓存。
class ElementManager {
  ElementManager()
      : spatialIndex = SpatialIndex<CanvasElement>(
          boundsOf: (element) => element.bounds,
        );

  /// 四叉树空间索引（元素 > 阈值时启用，见 [SpatialIndex]）。
  final SpatialIndex<CanvasElement> spatialIndex;

  Rect? _cachedContentBounds;
  int _cachedRevision = -1;

  /// 新增或替换元素（返回新状态，并标脏空间索引）。
  CanvasState add(CanvasState state, CanvasElement element) {
    spatialIndex.markDirty();
    return state.withElement(element);
  }

  /// 移除元素。
  CanvasState remove(CanvasState state, String id) {
    if (!state.elements.containsKey(id)) {
      return state;
    }
    spatialIndex.markDirty();
    return state.withoutElement(id);
  }

  /// 批量移除元素。
  CanvasState removeAll(CanvasState state, Iterable<String> ids) {
    final existing = ids.where(state.elements.containsKey);
    if (existing.isEmpty) {
      return state;
    }
    var next = state;
    for (final id in existing) {
      next = next.withoutElement(id);
    }
    spatialIndex.markDirty();
    return next;
  }

  /// 查询与 [rect] 相交的可见元素。
  List<CanvasElement> queryVisible(
    CanvasState state,
    Rect rect, {
    double margin = 0,
  }) =>
      ViewportCulling.cull(
        state.sortedElements,
        rect,
        spatialIndex,
        margin: margin,
      );

  /// 全部元素的内容包围盒（无元素时返回 null）；按修订号缓存。
  Rect? contentBounds(CanvasState state) {
    if (_cachedRevision == state.revision) {
      return _cachedContentBounds;
    }
    Rect? result;
    for (final element in state.elements.values) {
      if (!element.visible) {
        continue;
      }
      result = result == null
          ? element.bounds
          : result.expandToInclude(element.bounds);
    }
    _cachedContentBounds = result;
    _cachedRevision = state.revision;
    return result;
  }
}
