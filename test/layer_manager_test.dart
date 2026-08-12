import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('LayerManager', () {
    test('新增图层并设为活跃', () {
      final manager = LayerManager();
      var state = CanvasState();
      state = manager.addLayer(state, name: '图层 2');
      expect(state.layers, hasLength(2));
      expect(manager.activeLayerOf(state)!.name, '图层 2');
    });

    test('切换可见性 / 锁定 / 透明度', () {
      final manager = LayerManager();
      final state = CanvasState();
      final id = state.layers.first.id;

      final hidden = manager.toggleVisibility(state, id);
      expect(hidden.layerById(id)!.isVisible, isFalse);

      final locked = manager.toggleLock(state, id);
      expect(locked.layerById(id)!.isLocked, isTrue);

      final dimmed = manager.setOpacity(state, id, 0.5);
      expect(dimmed.layerById(id)!.opacity, 0.5);
    });

    test('移除图层连同其元素', () {
      final manager = LayerManager();
      var state = CanvasState();
      final id = state.layers.first.id;
      state = state.withElement(RectElement(
        id: 'r1',
        layerId: id,
        rect: const Rect.fromLTWH(0, 0, 10, 10),
      ));
      state = manager.removeLayer(state, id);
      expect(state.elements, isEmpty);
      // 不允许 0 图层。
      expect(state.layers, isNotEmpty);
    });

    test('重排序', () {
      final manager = LayerManager();
      var state = CanvasState();
      state = manager.addLayer(state, name: 'B');
      final firstId = state.layers.first.id;
      state = manager.reorder(state, 1, 0);
      expect(state.layers.first.id, isNot(firstId));
    });

    test('向下合并：元素并入下一层', () {
      final manager = LayerManager();
      var state = CanvasState();
      final bottomId = state.layers.first.id;
      state = manager.addLayer(state, name: '上层');
      final topId = manager.activeLayerOf(state)!.id;
      state = state.withElement(RectElement(
        id: 'r1',
        layerId: topId,
        rect: const Rect.fromLTWH(0, 0, 10, 10),
      ));
      state = manager.mergeDown(state, topId);
      expect(state.layers, hasLength(1));
      expect(state.elementById('r1')!.layerId, bottomId);
      // 底层无法合并。
      final unchanged = manager.mergeDown(state, bottomId);
      expect(unchanged.layers, hasLength(1));
    });
  });
}
