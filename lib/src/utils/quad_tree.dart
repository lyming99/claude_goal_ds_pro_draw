import 'dart:ui';

/// 四叉树空间索引：动态元素场景下加速区域查询。
///
/// 泛型 [T] 为被索引项，插入时需给出该项的包围盒。
/// 节点容量超过 [maxItems] 时细分，深度达到 [maxDepth] 后不再细分。
/// 插入超出树范围的项时自动扩大边界并整体重建。
class QuadTree<T> {
  QuadTree({
    Rect? bounds,
    this.maxItems = 8,
    this.maxDepth = 8,
  }) : _root = _Node<T>(
          bounds ?? const Rect.fromLTRB(-4096, -4096, 4096, 4096),
          maxItems,
          maxDepth,
        );


  /// 当前覆盖范围。
  Rect get bounds => _root.bounds;
  final int maxItems;
  final int maxDepth;

  _Node<T> _root;
  int _count = 0;

  /// 当前索引项数量。
  int get count => _count;

  /// 插入项及其包围盒；盒超出树范围时自动扩展树边界（整体重建）。
  void insert(T item, Rect itemBounds) {
    if (!_root.bounds.contains(itemBounds.topLeft) ||
        !_root.bounds.contains(itemBounds.bottomRight)) {
      _growToContain(itemBounds);
    }
    _root.insert(item, itemBounds);
    _count++;
  }

  /// 移除项（需要提供插入时的包围盒）；未找到则忽略。
  void remove(T item, Rect itemBounds) {
    final removed = _root.remove(item, itemBounds);
    if (removed) {
      _count--;
      _root.mergeIfSparse();
    }
  }

  /// 查询与 [queryRect] 相交的所有项。
  List<T> query(Rect queryRect) {
    final results = <T>[];
    _root.query(queryRect, results);
    return results;
  }

  /// 清空索引（保留当前边界）。
  void clear() {
    _root = _Node<T>(_root.bounds, maxItems, maxDepth);
    _count = 0;
  }

  void _growToContain(Rect rect) {
    // 收集现有项，扩大边界后整体重建。
    final items = <(T, Rect)>[];
    _root.collectAll(items);
    var newBounds = _root.bounds;
    while (newBounds.right < rect.right ||
        newBounds.bottom < rect.bottom ||
        newBounds.left > rect.left ||
        newBounds.top > rect.top) {
      newBounds = Rect.fromCenter(
        center: newBounds.center,
        width: newBounds.width * 2,
        height: newBounds.height * 2,
      );
    }
    final newRoot = _Node<T>(newBounds, maxItems, maxDepth);
    for (final (item, b) in items) {
      newRoot.insert(item, b);
    }
    _root = newRoot;
  }
}

class _Node<T> {
  _Node(this.bounds, this.maxItems, this.maxDepth, [this._depth = 0]);

  final Rect bounds;
  final int maxItems;
  final int maxDepth;
  final int _depth;

  final List<(T, Rect)> _items = [];
  List<_Node<T>>? _children;

  bool get _isLeaf => _children == null;

  void insert(T item, Rect itemBounds) {
    if (!_isLeaf) {
      final child = _childFor(itemBounds);
      if (child != null) {
        child.insert(item, itemBounds);
        return;
      }
    }
    _items.add((item, itemBounds));
    if (_isLeaf && _items.length > maxItems && _depth < maxDepth) {
      _subdivide();
    }
  }

  bool remove(T item, Rect itemBounds) {
    if (!_isLeaf) {
      final child = _childFor(itemBounds);
      if (child != null && child.remove(item, itemBounds)) {
        return true;
      }
    }
    final before = _items.length;
    _items.removeWhere((e) => identical(e.$1, item));
    return _items.length < before;
  }

  void query(Rect queryRect, List<T> results) {
    if (!bounds.overlaps(queryRect)) {
      return;
    }
    for (final (item, b) in _items) {
      if (b.overlaps(queryRect)) {
        results.add(item);
      }
    }
    if (!_isLeaf) {
      for (final child in _children!) {
        child.query(queryRect, results);
      }
    }
  }

  void collectAll(List<(T, Rect)> out) {
    out.addAll(_items);
    if (!_isLeaf) {
      for (final child in _children!) {
        child.collectAll(out);
      }
    }
  }

  /// 子节点总项数低于容量时合并回父节点，减少空节点开销。
  void mergeIfSparse() {
    if (_isLeaf) {
      return;
    }
    var total = _items.length;
    for (final child in _children!) {
      child.mergeIfSparse();
      total += child._items.length;
    }
    if (total <= maxItems) {
      for (final child in _children!) {
        child.collectAll(_items);
      }
      _children = null;
    }
  }

  _Node<T>? _childFor(Rect rect) {
    final children = _children;
    if (children == null) {
      return null;
    }
    final center = bounds.center;
    final inLeft = rect.right <= center.dx;
    final inRight = rect.left >= center.dx;
    final inTop = rect.bottom <= center.dy;
    final inBottom = rect.top >= center.dy;
    if (inLeft && inTop) return children[0]; // 左上
    if (inRight && inTop) return children[1]; // 右上
    if (inLeft && inBottom) return children[2]; // 左下
    if (inRight && inBottom) return children[3]; // 右下
    return null; // 跨象限的项保留在本节点
  }

  void _subdivide() {
    final halfW = bounds.width / 2;
    final halfH = bounds.height / 2;
    _children = [
      _Node<T>(Rect.fromLTWH(bounds.left, bounds.top, halfW, halfH),
          maxItems, maxDepth, _depth + 1),
      _Node<T>(Rect.fromLTWH(bounds.left + halfW, bounds.top, halfW, halfH),
          maxItems, maxDepth, _depth + 1),
      _Node<T>(Rect.fromLTWH(bounds.left, bounds.top + halfH, halfW, halfH),
          maxItems, maxDepth, _depth + 1),
      _Node<T>(
          Rect.fromLTWH(bounds.left + halfW, bounds.top + halfH, halfW, halfH),
          maxItems,
          maxDepth,
          _depth + 1),
    ];
    final pending = List<(T, Rect)>.from(_items);
    _items.clear();
    for (final (item, b) in pending) {
      final child = _childFor(b);
      if (child != null) {
        child.insert(item, b);
      } else {
        _items.add((item, b));
      }
    }
  }
}
