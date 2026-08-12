
import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('元素', () {
    test('RectElement 命中测试（填充 vs 仅描边）', () {
      final filled = RectElement(
        id: 'r1',
        layerId: 'l',
        rect: const Rect.fromLTWH(0, 0, 100, 60),
        fill: const PaintStyle(color: Color(0xFF0000FF)),
      );
      expect(filled.hitTest(const Offset(50, 30)), isTrue);

      final stroked = RectElement(
        id: 'r2',
        layerId: 'l',
        rect: const Rect.fromLTWH(0, 0, 100, 60),
      );
      expect(stroked.hitTest(const Offset(50, 30)), isFalse); // 空心中心
      expect(stroked.hitTest(const Offset(0, 30)), isTrue); // 边缘
    });

    test('EllipseElement 命中测试', () {
      final ellipse = EllipseElement(
        id: 'e1',
        layerId: 'l',
        rect: const Rect.fromLTWH(0, 0, 100, 50),
        fill: const PaintStyle(color: Color(0xFF00FF00)),
      );
      expect(ellipse.hitTest(const Offset(50, 25)), isTrue);
      expect(ellipse.hitTest(const Offset(100, 50)), isFalse); // 角部在椭圆外
    });

    test('LineElement 命中测试', () {
      final line = LineElement(
        id: 'l1',
        layerId: 'l',
        start: const Offset(0, 0),
        end: const Offset(100, 0),
        style: const PaintStyle(strokeWidth: 4),
      );
      expect(line.hitTest(const Offset(50, 2)), isTrue);
      expect(line.hitTest(const Offset(50, 20)), isFalse);
    });

    test('translate / scaleElement 返回新实例', () {
      final rect = RectElement(
        id: 'r1',
        layerId: 'l',
        rect: const Rect.fromLTWH(0, 0, 100, 60),
      );
      final moved = rect.translate(const Offset(10, 5));
      expect(moved.bounds.left, 10);
      expect(moved.bounds.top, 5);
      expect(rect.bounds.left, 0); // 原实例不变

      final scaled = rect.scaleElement(2, pivot: const Offset(0, 0));
      expect(scaled.bounds.width, 200);
      expect(scaled.bounds.height, 120);
    });

    test('PathElement bounds 与 hitTest', () {
      final path = PathElement(
        id: 'p1',
        layerId: 'l',
        points: const [
          PathPoint(position: Offset(0, 0)),
          PathPoint(position: Offset(50, 50)),
          PathPoint(position: Offset(100, 0)),
        ],
      );
      expect(path.bounds.contains(const Offset(50, 25)), isTrue);
      expect(path.hitTest(const Offset(25, 25)), isTrue); // 路径上
      expect(path.hitTest(const Offset(50, 100)), isFalse);
    });

    test('ArrowElement 命中测试与端点样式序列化', () {
      final arrow = ArrowElement(
        id: 'a1',
        layerId: 'l',
        start: const Offset(0, 0),
        end: const Offset(100, 0),
        endHead: const ArrowHeadStyle(type: ArrowHeadType.triangle, size: 15),
      );
      expect(arrow.hitTest(const Offset(50, 1)), isTrue);
      final json = arrow.toJson();
      expect(json['endHead']['type'], ArrowHeadType.triangle.index);
      final restored = ArrowElement.fromJson(json);
      expect(restored.endHead.size, 15);
      expect(restored.endHead.type, ArrowHeadType.triangle);
    });

    test('TextElement bounds 随文本变化', () {
      final text = TextElement(
        id: 't1',
        layerId: 'l',
        position: const Offset(10, 20),
        text: 'Hello',
        style: TextStyle(fontSize: 20),
      );
      final longer = text.copyWith(text: 'Hello World!');
      expect(longer.bounds.width, greaterThan(text.bounds.width));
    });

    test('全部元素 toJson/fromJson 往返', () {
      final elements = <CanvasElement>[
        PathElement(
          id: 'p1',
          layerId: 'l',
          points: const [
            PathPoint(position: Offset(0, 0), pressure: 0.8),
            PathPoint(position: Offset(10, 20), pressure: 0.3),
          ],
          style: const PaintStyle(color: Color(0xFF123456), strokeWidth: 3),
        ),
        LineElement(
          id: 'l1',
          layerId: 'l',
          start: const Offset(0, 0),
          end: const Offset(100, 100),
          style: const PaintStyle(strokeWidth: 2, dashPattern: [6, 4]),
        ),
        RectElement(
          id: 'r1',
          layerId: 'l',
          rect: const Rect.fromLTWH(5, 5, 80, 40),
          borderRadius: 8,
          stroke: const PaintStyle(strokeWidth: 2),
          fill: const PaintStyle(color: Color(0xFF00FF00)),
        ),
        EllipseElement(
          id: 'e1',
          layerId: 'l',
          rect: const Rect.fromLTWH(5, 5, 80, 40),
        ),
        TextElement(
          id: 't1',
          layerId: 'l',
          position: const Offset(1, 2),
          text: '中文文本',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ];
      for (final element in elements) {
        final json = element.toJson();
        final restored = ElementRendererRegistry.fromJson(
          element.type,
          json,
        );
        expect(restored, isNotNull, reason: element.type);
        expect(restored!.toJson(), json, reason: element.type);
      }
    });
  });
}
