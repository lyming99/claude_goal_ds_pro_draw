import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('CanvasController', () {
    late CanvasController controller;
    late String layerId;

    setUp(() {
      controller = CanvasController();
      layerId = controller.activeLayerId;
    });

    RectElement rect(String id, {double x = 0, double y = 0}) => RectElement(
          id: id,
          layerId: layerId,
          rect: Rect.fromLTWH(x, y, 50, 40),
          fill: const PaintStyle(color: Color(0xFFAAAAAA)),
        );

    test('内置工具已注册且默认选择工具', () {
      expect(controller.currentTool, isA<SelectTool>());
      expect(controller.toolManager.tools.length, greaterThanOrEqualTo(10));
      for (final id in [
        SelectTool.toolId,
        PenTool.toolId,
        HighlighterTool.toolId,
        LineTool.toolId,
        RectTool.toolId,
        EllipseTool.toolId,
        ArrowTool.toolId,
        TextTool.toolId,
        EraserTool.toolId,
        PanTool.toolId,
      ]) {
        expect(controller.toolManager.toolById(id), isNotNull, reason: id);
      }
    });

    test('新增元素自动分配递增 zIndex', () {
      controller.addElement(rect('r1'));
      controller.addElement(rect('r2', x: 100));
      expect(controller.elementById('r2')!.zIndex,
          greaterThan(controller.elementById('r1')!.zIndex));
    });

    test('addElement/removeElement 可撤销重做', () {
      controller.addElement(rect('r1'));
      expect(controller.canUndo, isTrue);
      controller.undo();
      expect(controller.elementById('r1'), isNull);
      expect(controller.canRedo, isTrue);
      controller.redo();
      expect(controller.elementById('r1'), isNotNull);
    });

    test('批量删除原子撤销', () {
      controller.addElement(rect('r1'));
      controller.addElement(rect('r2', x: 100));
      controller.addElement(rect('r3', x: 200));
      controller.removeElements(['r1', 'r3']);
      expect(controller.elements.map((e) => e.id), ['r2']);
      controller.undo();
      expect(controller.elements, hasLength(3));
    });

    test('选择与顶层命中', () {
      controller.addElement(rect('r1'));
      controller.addElement(rect('r2', x: 60));
      // r2 在上层（zIndex 更大），重叠区域命中 r2。
      final hit = controller.hitTestElement(const Offset(70, 20));
      expect(hit!.id, 'r2');
      controller.select(hit.id);
      expect(controller.isSelected('r2'), isTrue);
      expect(controller.selectedElements.single.id, 'r2');
    });

    test('框选', () {
      controller.addElement(rect('r1', x: 0));
      controller.addElement(rect('r2', x: 200));
      controller.selectInRect(const Rect.fromLTWH(-10, -10, 80, 60));
      expect(controller.selectedElements.map((e) => e.id), ['r1']);
    });

    test('移动与方向键微调', () {
      controller.addElement(rect('r1'));
      controller.select('r1');
      controller.nudgeSelection(const Offset(10, 5));
      expect(controller.elementById('r1')!.bounds.left, 10);
      controller.undo();
      expect(controller.elementById('r1')!.bounds.left, 0);
    });

    test('复制选中', () {
      controller.addElement(rect('r1'));
      controller.select('r1');
      controller.duplicateSelection();
      expect(controller.elements, hasLength(2));
      final clone = controller.selectedElements.single;
      expect(clone.id, isNot('r1'));
      expect(clone.bounds.left, 20);
    });

    test('置顶置底', () {
      controller.addElement(rect('r1'));
      controller.addElement(rect('r2', x: 100));
      controller.select('r1');
      controller.bringToFront();
      expect(controller.elementById('r1')!.zIndex,
          greaterThan(controller.elementById('r2')!.zIndex));
      controller.sendToBack();
      expect(controller.elementById('r1')!.zIndex,
          lessThan(controller.elementById('r2')!.zIndex));
    });

    test('锁定图层拒绝编辑', () {
      controller.addElement(rect('r1'));
      controller.toggleLayerLock(layerId);
      expect(controller.isActiveLayerLocked, isTrue);
      // 锁定后删除/更新被拒绝。
      controller.removeElement('r1');
      expect(controller.elementById('r1'), isNotNull);
      controller.updateElement(
        'r1',
        controller.elementById('r1')!.translate(const Offset(5, 5)),
      );
      expect(controller.elementById('r1')!.bounds.left, 0);
      // 解锁后可删除。
      controller.toggleLayerLock(layerId);
      controller.removeElement('r1');
      expect(controller.elementById('r1'), isNull);
    });

    test('内容包围盒', () {
      expect(controller.contentBounds, isNull);
      controller.addElement(rect('r1', x: -100, y: -50));
      controller.addElement(rect('r2', x: 300, y: 200));
      final bounds = controller.contentBounds!;
      expect(bounds.contains(const Offset(-100, -50)), isTrue);
      expect(bounds.contains(const Offset(349, 239)), isTrue);
    });

    test('预览与框选矩形状态', () {
      controller.setPreviewElement(rect('preview'));
      expect(controller.previewElement, isNotNull);
      controller.setPreviewElement(null);
      expect(controller.previewElement, isNull);
      controller.marqueeRect = const Rect.fromLTWH(0, 0, 10, 10);
      expect(controller.marqueeRect, isNotNull);
    });

    test('清空画布可撤销', () {
      controller.addElement(rect('r1'));
      controller.addElement(rect('r2', x: 100));
      controller.clear();
      expect(controller.elements, isEmpty);
      controller.undo();
      expect(controller.elements, hasLength(2));
    });

    test('工具事件分发（画笔绘制一条路径）', () {
      controller.setTool(PenTool.toolId);
      controller.updateBrushSettings(
        const BrushSettings(color: Color(0xFF000000), width: 2),
      );
      const transform = CanvasTransform.identity;
      controller.handleEvent(CanvasPointerDownEvent(
        screenPoint: const Offset(0, 0),
        worldPoint: const Offset(0, 0),
        transform: transform,
      ));
      for (var i = 1; i <= 20; i++) {
        controller.handleEvent(CanvasPointerMoveEvent(
          screenPoint: Offset(i.toDouble(), i.toDouble()),
          worldPoint: Offset(i.toDouble(), i.toDouble()),
          transform: transform,
        ));
      }
      final result = controller.handleEvent(CanvasPointerUpEvent(
        screenPoint: const Offset(20, 20),
        worldPoint: const Offset(20, 20),
        transform: transform,
      ));
      expect(result, isA<ToolResultElement>());
      final paths =
          controller.elements.whereType<PathElement>().toList();
      expect(paths, hasLength(1));
      expect(paths.first.points.length, lessThanOrEqualTo(21));
      expect(paths.first.layerId, layerId);
    });
  });
}
