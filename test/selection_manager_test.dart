import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

List<RectElement> _elements() => [
      RectElement(
        id: 'a',
        layerId: 'l',
        rect: const Rect.fromLTWH(0, 0, 10, 10),
      ),
      RectElement(
        id: 'b',
        layerId: 'l',
        rect: const Rect.fromLTWH(100, 100, 10, 10),
      ),
      RectElement(
        id: 'c',
        layerId: 'l',
        rect: const Rect.fromLTWH(200, 200, 10, 10),
      ),
    ];

void main() {
  group('SelectionManager', () {
    test('单选 / 叠加 / 取消', () {
      final manager = SelectionManager();
      manager.select('a');
      expect(manager.selectedIds, {'a'});
      manager.select('b', addToSelection: true);
      expect(manager.selectedIds, {'a', 'b'});
      manager.select('c'); // 非叠加 → 替换
      expect(manager.selectedIds, {'c'});
      manager.deselectAll();
      expect(manager.selectedIds, isEmpty);
    });

    test('框选：完全包含才选中', () {
      final manager = SelectionManager();
      manager.selectInRect(
        const Rect.fromLTWH(-10, -10, 40, 40),
        _elements(),
      );
      expect(manager.selectedIds, {'a'});
    });

    test('全选与移除', () {
      final manager = SelectionManager();
      manager.selectAll(_elements());
      expect(manager.selectedIds, hasLength(3));
      manager.removeFromSelection('b');
      expect(manager.selectedIds, {'a', 'c'});
      expect(manager.isSelected('a'), isTrue);
    });

    test('getSelectedElements 过滤', () {
      final manager = SelectionManager();
      manager.setSelection({'a', 'c'});
      final selected = manager.getSelectedElements(_elements());
      expect(selected.map((e) => e.id).toSet(), {'a', 'c'});
    });
  });
}
