import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

RectElement _rect(String id, {double x = 0}) => RectElement(
      id: id,
      layerId: 'layer-1',
      rect: Rect.fromLTWH(x, 0, 100, 50),
    );

void main() {
  group('HistoryManager', () {
    late CanvasState state;
    late HistoryManager history;

    setUp(() {
      state = CanvasState(layers: [
        CanvasLayer(id: 'layer-1', name: '图层 1'),
      ]);
      history = HistoryManager(maxHistory: 10);
    });

    test('execute 后 canUndo，undo 恢复，redo 重放', () {
      final element = _rect('r1');
      state = history.execute(AddElementCommand(element), state);
      expect(state.elementById('r1'), isNotNull);
      expect(history.canUndo, isTrue);
      expect(history.canRedo, isFalse);

      state = history.undo(state);
      expect(state.elementById('r1'), isNull);
      expect(history.canUndo, isFalse);
      expect(history.canRedo, isTrue);

      state = history.redo(state);
      expect(state.elementById('r1'), isNotNull);
      expect(history.canUndo, isTrue);
    });

    test('新命令清空重做栈', () {
      state = history.execute(AddElementCommand(_rect('r1')), state);
      state = history.undo(state);
      expect(history.canRedo, isTrue);
      state = history.execute(AddElementCommand(_rect('r2')), state);
      expect(history.canRedo, isFalse);
    });

    test('批量命令整体撤销', () {
      final batch = BatchCommand([
        AddElementCommand(_rect('r1')),
        AddElementCommand(_rect('r2', x: 200)),
      ]);
      state = history.execute(batch, state);
      expect(state.elements, hasLength(2));
      state = history.undo(state);
      expect(state.elements, isEmpty);
      state = history.redo(state);
      expect(state.elements, hasLength(2));
    });

    test('MoveElementCommand 往返', () {
      final element = _rect('r1');
      state = history.execute(AddElementCommand(element), state);
      state = history.execute(
        MoveElementCommand.byDelta(element, const Offset(30, 40)),
        state,
      );
      expect(state.elementById('r1')!.bounds.left, 30);
      state = history.undo(state);
      expect(state.elementById('r1')!.bounds.left, 0);
      state = history.undo(state);
      expect(state.elementById('r1'), isNull);
    });

    test('超过 maxHistory 丢弃最旧命令', () {
      final small = HistoryManager(maxHistory: 3);
      var s = state;
      for (var i = 0; i < 5; i++) {
        s = small.execute(AddElementCommand(_rect('r$i')), s);
      }
      expect(small.undoCount, 3);
      // 回退 3 次后应剩前 2 个元素。
      s = small.undo(s);
      s = small.undo(s);
      s = small.undo(s);
      expect(small.canUndo, isFalse);
      expect(s.elements.keys.toSet(), {'r0', 'r1'});
    });
  });
}
