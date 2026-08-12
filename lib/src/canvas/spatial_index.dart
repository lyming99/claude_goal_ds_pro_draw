import 'dart:ui';

import '../utils/quad_tree.dart';

/// 空间索引门面：元素少时线性扫描，超过阈值时惰性构建四叉树加速。
///
/// 构建策略（见 SPEC 附录 D10）：任何元素变更调用 [markDirty] 标脏，
/// 下次查询且元素数超过 [threshold] 时整体重建。绘制拖拽期间状态不变
/// （仅预览更新），重建成本被摊薄到每次提交。
class SpatialIndex<T> {
  SpatialIndex({
    required this.boundsOf,
    this.threshold = 200,
  });

  /// 提取项包围盒。
  final Rect Function(T item) boundsOf;

  /// 启用四叉树的元素数阈值。
  final int threshold;

  QuadTree<T>? _tree;
  bool _dirty = true;

  /// 标记索引失效（元素增删改后调用）。
  void markDirty() {
    _dirty = true;
  }

  /// 查询与 [rect] 相交的所有项。
  List<T> query(List<T> source, Rect rect) {
    if (source.length <= threshold) {
      final result = <T>[];
      for (final item in source) {
        if (boundsOf(item).overlaps(rect)) {
          result.add(item);
        }
      }
      return result;
    }
    _ensureBuilt(source);
    return _tree!.query(rect);
  }

  /// 清空索引（文档重建后调用）。
  void clear() {
    _tree = null;
    _dirty = true;
  }

  void _ensureBuilt(List<T> source) {
    if (!_dirty && _tree != null) {
      return;
    }
    final tree = QuadTree<T>();
    for (final item in source) {
      tree.insert(item, boundsOf(item));
    }
    _tree = tree;
    _dirty = false;
  }
}
