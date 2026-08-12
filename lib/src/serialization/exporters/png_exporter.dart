import 'dart:ui' as ui;

import 'dart:typed_data';
import 'dart:ui';

import '../../elements/canvas_element.dart';
import '../../elements/element_registry.dart';
import '../../utils/math_utils.dart';

/// PNG 导出：将元素渲染为位图。
///
/// 使用 PictureRecorder → toImage（离屏渲染，不依赖 Widget 树），
/// 支持自定义像素倍率与背景色。
class PngExporter {
  PngExporter._();

  /// 导出 PNG 字节。
  ///
  /// [bounds] 缺省为全部元素的包围盒（加 [padding]）；
  /// [pixelScale] 为输出像素倍率（默认 2，高清输出）。
  static Future<Uint8List> export(
    List<CanvasElement> elements, {
    Rect? bounds,
    Color background = const Color(0xFFFFFFFF),
    double padding = 20,
    double pixelScale = 2,
  }) async {
    ElementRendererRegistry.ensureBuiltin();
    final visibleElements =
        elements.where((e) => e.visible).toList(growable: false);
    if (visibleElements.isEmpty) {
      throw StateError('没有可导出的元素');
    }
    final content = bounds ??
        unionOfRects([for (final e in visibleElements) e.bounds])!;
    final exportRect = content.inflate(padding);

    final width = (exportRect.width * pixelScale).ceil();
    final height = (exportRect.height * pixelScale).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(background, BlendMode.src);
    canvas.scale(pixelScale);
    canvas.translate(-exportRect.left, -exportRect.top);
    for (final element in visibleElements) {
      paintElement(canvas, element);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return byteData!.buffer.asUint8List();
  }
}
