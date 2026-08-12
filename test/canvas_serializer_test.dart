import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('CanvasSerializer', () {
    test('完整文档往返', () {
      final controller = CanvasController();
      final layer1 = controller.activeLayer!.id;
      controller.addElement(RectElement(
        id: 'r1',
        layerId: layer1,
        rect: const Rect.fromLTWH(10, 10, 100, 50),
        fill: const PaintStyle(color: Color(0xFFFF0000)),
      ));
      controller.addElement(TextElement(
        id: 't1',
        layerId: layer1,
        position: const Offset(200, 100),
        text: '你好世界',
      ));
      controller.addLayer(name: '第二层');
      final layer2 = controller.activeLayer!.id;
      controller.addElement(LineElement(
        id: 'l1',
        layerId: layer2,
        start: const Offset(0, 0),
        end: const Offset(300, 300),
      ));

      final json = CanvasSerializer.toJson(
        controller,
        transform: const CanvasTransform(scale: 2, offset: Offset(5, 6)),
      );
      expect(json['version'], CanvasSerializer.version);
      expect(json['layers'], hasLength(2));

      // 恢复进新控制器。
      final restored = CanvasController();
      final view = InfiniteCanvasController(canvasController: restored);
      CanvasSerializer.fromJson(json, restored, view: view);
      expect(restored.elements, hasLength(3));
      expect(restored.layers, hasLength(2));
      expect((restored.elementById('t1') as TextElement).text, '你好世界');
      expect(restored.elementById('l1')!.layerId, isNot(layer1));
      expect(view.transform.scale, 2);
      expect(view.transform.offset, const Offset(5, 6));
      // 撤销历史被清空。
      expect(restored.canUndo, isFalse);
    });

    test('SVG 导出包含全部类型', () {
      final svg = SvgExporter.export([
        RectElement(
          id: 'r1',
          layerId: 'l',
          rect: const Rect.fromLTWH(0, 0, 100, 50),
          stroke: const PaintStyle(strokeWidth: 2),
        ),
        EllipseElement(
          id: 'e1',
          layerId: 'l',
          rect: const Rect.fromLTWH(0, 100, 100, 50),
          fill: const PaintStyle(color: Color(0xFF00FF00)),
        ),
        LineElement(
          id: 'l1',
          layerId: 'l',
          start: const Offset(0, 0),
          end: const Offset(10, 10),
        ),
        ArrowElement(
          id: 'a1',
          layerId: 'l',
          start: const Offset(0, 0),
          end: const Offset(50, 0),
        ),
        PathElement(
          id: 'p1',
          layerId: 'l',
          points: const [
            PathPoint(position: Offset(0, 0)),
            PathPoint(position: Offset(5, 5)),
          ],
        ),
        TextElement(
          id: 't1',
          layerId: 'l',
          position: const Offset(0, 0),
          text: 'A & B <C>',
        ),
      ]);
      expect(svg, contains('<rect'));
      expect(svg, contains('<ellipse'));
      expect(svg, contains('<line'));
      expect(svg, contains('<polygon')); // 箭头
      expect(svg, contains('<polyline')); // 路径
      expect(svg, contains('<text'));
      expect(svg, contains('A &amp; B &lt;C&gt;')); // XML 转义
    });

    test('PNG 导出产生非空字节', () async {
      final bytes = await PngExporter.export([
        RectElement(
          id: 'r1',
          layerId: 'l',
          rect: const Rect.fromLTWH(0, 0, 100, 80),
          fill: const PaintStyle(color: Color(0xFF0000FF)),
        ),
        EllipseElement(
          id: 'e1',
          layerId: 'l',
          rect: const Rect.fromLTWH(20, 20, 60, 40),
          stroke: const PaintStyle(color: Color(0xFFFF0000), strokeWidth: 4),
        ),
      ]);
      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(100));
      // PNG 魔数。
      expect(bytes.sublist(0, 8),
          [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    });
  });
}
