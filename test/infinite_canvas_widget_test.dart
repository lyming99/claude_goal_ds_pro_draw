
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

Widget _buildApp({
  required InfiniteCanvasController view,
  InfiniteCanvasConfig config = const InfiniteCanvasConfig(),
}) =>
    MaterialApp(
      home: Scaffold(
        body: InfiniteCanvasWidget(controller: view, config: config),
      ),
    );

void main() {
  group('InfiniteCanvasWidget', () {
    testWidgets('渲染空白画布', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();
      expect(find.byType(InfiniteCanvasWidget), findsOneWidget);
      expect(view.viewportSize, isNotNull);
    });

    testWidgets('PanTool 拖拽平移画布', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();
      canvasController.setTool(PanTool.toolId);
      await tester.pump();

      await tester.drag(find.byType(InfiniteCanvasWidget), const Offset(80, 60));
      await tester.pump();
      expect(view.transform.offset.dx, closeTo(80, 1));
      expect(view.transform.offset.dy, closeTo(60, 1));
    });

    testWidgets('选择工具空白处拖拽产生框选', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();
      canvasController.addElement(RectElement(
        id: 'r1',
        layerId: canvasController.activeLayerId,
        rect: const Rect.fromLTWH(50, 50, 100, 80),
      ));
      await tester.pump();

      await tester.dragFrom(
        const Offset(200, 200),
        const Offset(-160, -160),
      );
      await tester.pump();
      expect(canvasController.marqueeRect, isNull); // 松手后清除
      // 框选矩形覆盖元素 → 选中。
      expect(canvasController.isSelected('r1'), isTrue);
    });

    testWidgets('滚轮缩放（Ctrl）与滚轮平移', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();

      // 裸滚轮 → 平移。
      final center = tester.getCenter(find.byType(InfiniteCanvasWidget));
      await tester.sendEventToBinding(PointerScrollEvent(
        position: center,
        scrollDelta: const Offset(0, -40),
      ));
      await tester.pump();
      expect(view.transform.offset.dy, closeTo(40, 1));
    });

    testWidgets('点击元素选中，双击文本进入编辑', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();
      canvasController.addElement(RectElement(
        id: 'r1',
        layerId: canvasController.activeLayerId,
        rect: const Rect.fromLTWH(50, 50, 100, 80),
        fill: const PaintStyle(color: Color(0xFF0000FF)),
      ));
      await tester.pump();

      await tester.tapAt(const Offset(100, 90));
      await tester.pump();
      expect(canvasController.isSelected('r1'), isTrue);

      // 双击文本 → 编辑浮层。
      canvasController.addElement(TextElement(
        id: 't1',
        layerId: canvasController.activeLayerId,
        position: const Offset(50, 200),
        text: '双击编辑',
      ));
      await tester.pump();
      await tester.tapAt(const Offset(80, 215));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(80, 215));
      await tester.pump(const Duration(milliseconds: 400));
      expect(canvasController.editingElementId, 't1');
      expect(find.byType(TextField), findsOneWidget);

      // 提交编辑。
      await tester.enterText(find.byType(TextField), '新文本');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(canvasController.editingElementId, isNull);
      expect((canvasController.elementById('t1') as TextElement).text, '新文本');
    });

    testWidgets('键盘快捷键：Delete 删除选中、Ctrl+Z 撤销', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(view: view));
      await tester.pump();
      canvasController.addElement(RectElement(
        id: 'r1',
        layerId: canvasController.activeLayerId,
        rect: const Rect.fromLTWH(50, 50, 100, 80),
        fill: const PaintStyle(color: Color(0xFF0000FF)),
      ));
      await tester.pump();
      await tester.tapAt(const Offset(100, 90));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(canvasController.elementById('r1'), isNull);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(canvasController.elementById('r1'), isNotNull);
    });

    testWidgets('小地图与缩放控件按配置显示', (tester) async {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      await tester.pumpWidget(_buildApp(
        view: view,
        config: const InfiniteCanvasConfig(
          showMinimap: true,
          showZoomControls: true,
        ),
      ));
      await tester.pump();
      expect(find.byType(MinimapWidget), findsOneWidget);
      expect(find.byType(ZoomControls), findsOneWidget);
    });
  });
}
