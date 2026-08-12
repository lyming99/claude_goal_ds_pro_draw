import 'dart:ui';

import '../canvas/spatial_index.dart';
import '../elements/canvas_element.dart';

/// 视锥剔除：只返回与可见世界矩形相交的可见元素。
///
/// 内部由 [SpatialIndex] 决定走线性扫描（元素少）还是四叉树查询。
class ViewportCulling {
  ViewportCulling._();

  /// 剔除：返回 [visibleRect]（可外扩 [margin]）内的可见元素。
  static List<CanvasElement> cull(
    List<CanvasElement> elements,
    Rect visibleRect,
    SpatialIndex<CanvasElement> index, {
    double margin = 0,
  }) {
    if (elements.isEmpty) {
      return const [];
    }
    final rect = margin > 0 ? visibleRect.inflate(margin) : visibleRect;
    final candidates = index.query(elements, rect);
    if (margin == 0) {
      candidates.retainWhere((e) => e.visible);
    } else {
      candidates
          .retainWhere((e) => e.visible && e.bounds.overlaps(visibleRect));
    }
    return candidates;
  }
}
