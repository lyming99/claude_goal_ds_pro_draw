import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('CanvasTransform', () {
    test('单位变换下屏幕/世界坐标往返一致', () {
      const t = CanvasTransform.identity;
      const screen = Offset(123, 456);
      expect(t.screenToWorld(t.worldToScreen(screen)), screen);
      expect(t.worldToScreen(screen), screen);
    });

    test('平移 + 缩放后的坐标往返一致', () {
      const t = CanvasTransform(scale: 2.5, offset: Offset(80, -40));
      const world = Offset(50, 90);
      final screen = t.worldToScreen(world);
      expect(screen, const Offset(80 + 50 * 2.5, -40 + 90 * 2.5));
      expect(t.screenToWorld(screen), world);
    });

    test('焦点缩放保持焦点下的世界点不动', () {
      const t = CanvasTransform(scale: 1.0, offset: Offset(100, 50));
      const focal = Offset(300, 200);
      final worldAtFocal = t.screenToWorld(focal);
      final zoomed = t.zoomTo(2.0, focal);
      expect(zoomed.worldToScreen(worldAtFocal), focal);
    });

    test('缩放钳制在 0.1 ~ 10.0', () {
      const t = CanvasTransform.identity;
      expect(t.zoomTo(0.01, Offset.zero).scale, CanvasTransform.minScale);
      expect(t.zoomTo(50, Offset.zero).scale, CanvasTransform.maxScale);
    });

    test('visibleWorldRect 正确反映视口', () {
      const t = CanvasTransform(scale: 2.0, offset: Offset(-100, -50));
      const viewport = Size(400, 300);
      final rect = t.visibleWorldRect(viewport);
      expect(rect.left, 50);
      expect(rect.top, 25);
      expect(rect.width, 200);
      expect(rect.height, 150);
    });

    test('pan 返回新实例且不动原实例', () {
      const t = CanvasTransform.identity;
      final panned = t.pan(const Offset(10, 20));
      expect(panned.offset, const Offset(10, 20));
      expect(t.offset, Offset.zero);
    });

    test('相等性与 hashCode', () {
      const a = CanvasTransform(scale: 2, offset: Offset(1, 2));
      const b = CanvasTransform(scale: 2, offset: Offset(1, 2));
      const c = CanvasTransform(scale: 2, offset: Offset(1, 3));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });
  });

  group('InfiniteCanvasController', () {
    test('zoomToFit 将内容居中', () {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      view.setViewportSize(const Size(1000, 800));
      const content = Rect.fromLTWH(0, 0, 200, 100);
      view.zoomToFit(content, padding: 0, maxScale: 10);
      expect(view.transform.scale, closeTo(5.0, 1e-9));
      final center = view.worldToScreen(content.center);
      expect(center.dx, closeTo(500, 1e-9));
      expect(center.dy, closeTo(400, 1e-9));
    });

    test('惯性滚动逐步衰减并停止', () {
      final canvasController = CanvasController();
      final view = InfiniteCanvasController(canvasController: canvasController);
      view.startFling(const Offset(2000, 0));
      expect(view.isFlinging, isTrue);
      var guard = 0;
      while (view.isFlinging && guard < 600) {
        view.stepFling(const Duration(milliseconds: 16));
        guard++;
      }
      expect(view.isFlinging, isFalse);
      expect(view.transform.offset.dx, greaterThan(0));
    });
  });
}
