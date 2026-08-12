import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('QuadTree', () {
    test('插入后可按区域查询', () {
      final tree = QuadTree<int>();
      tree.insert(1, const Rect.fromLTWH(0, 0, 10, 10));
      tree.insert(2, const Rect.fromLTWH(100, 100, 10, 10));
      tree.insert(3, const Rect.fromLTWH(200, 200, 10, 10));

      final result = tree.query(const Rect.fromLTWH(90, 90, 30, 30));
      expect(result, contains(2));
      expect(result, isNot(contains(1)));
      expect(result, isNot(contains(3)));
      expect(tree.count, 3);
    });

    test('移除后查询不到', () {
      final tree = QuadTree<int>();
      const bounds = Rect.fromLTWH(50, 50, 10, 10);
      tree.insert(42, bounds);
      tree.remove(42, bounds);
      expect(tree.count, 0);
      expect(tree.query(const Rect.fromLTWH(0, 0, 200, 200)), isEmpty);
    });

    test('大量元素（含细分）查询正确性', () {
      final tree = QuadTree<int>();
      final items = <int, Rect>{};
      final random = math.Random(7);
      for (var i = 0; i < 500; i++) {
        final rect = Rect.fromLTWH(
          random.nextDouble() * 400 - 200,
          random.nextDouble() * 400 - 200,
          5,
          5,
        );
        tree.insert(i, rect);
        items[i] = rect;
      }
      expect(tree.count, 500);
      // 与线性扫描对比。
      final queryRect = const Rect.fromLTWH(-50, -50, 120, 120);
      final expected = [
        for (final e in items.entries)
          if (e.value.overlaps(queryRect)) e.key,
      ];
      final actual = tree.query(queryRect)..sort();
      expected.sort();
      expect(actual, expected);
    });

    test('超出边界的插入自动扩展', () {
      final tree = QuadTree<int>();
      tree.insert(1, const Rect.fromLTWH(100000, 100000, 10, 10));
      expect(tree.query(const Rect.fromLTWH(99990, 99990, 30, 30)), [1]);
    });
  });

  group('SpatialIndex', () {
    test('超过阈值启用四叉树，结果与线性一致', () {
      final index = SpatialIndex<int>(boundsOf: (i) => Rect.fromLTWH(i * 10, 0, 5, 5));
      final source = [for (var i = 0; i < 300; i++) i];
      final result = index.query(source, const Rect.fromLTWH(0, 0, 50, 5));
      expect(result, [0, 1, 2, 3, 4]);
    });
  });
}
