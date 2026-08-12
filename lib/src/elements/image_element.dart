import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../utils/math_utils.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';

/// 图片元素：位图 + 矩形放置区域。
class ImageElement extends CanvasElement {
  const ImageElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.rect,
    this.image,
    this.imageBytes,
    this.fit = BoxFit.contain,
  });

  @override
  String get type => 'image';

  /// 放置区域（世界坐标）。
  final Rect rect;

  /// 已解码的图片（运行时渲染用）。
  final ui.Image? image;

  /// 原始图片字节（序列化 / 重新解码用）。
  final Uint8List? imageBytes;

  /// 适配模式。
  final BoxFit fit;

  @override
  Rect get bounds => rect;

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) =>
      rect.inflate(tolerance).contains(worldPoint);

  /// 异步解码字节为图片（使用 instantiateImageCodec，不阻塞主线程）。
  static Future<ImageElement> fromBytes(
    Uint8List bytes, {
    required String id,
    required String layerId,
    required Rect rect,
    bool visible = true,
    double opacity = 1.0,
    int zIndex = 0,
    BoxFit fit = BoxFit.contain,
  }) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return ImageElement(
      id: id,
      layerId: layerId,
      visible: visible,
      opacity: opacity,
      zIndex: zIndex,
      rect: rect,
      image: frame.image,
      imageBytes: bytes,
      fit: fit,
    );
  }

  @override
  ImageElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Rect? rect,
    ui.Image? image,
    Uint8List? imageBytes,
    BoxFit? fit,
  }) =>
      ImageElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        rect: rect ?? this.rect,
        image: image ?? this.image,
        imageBytes: imageBytes ?? this.imageBytes,
        fit: fit ?? this.fit,
      );

  @override
  ImageElement translate(Offset delta) => copyWith(rect: rect.shift(delta));

  @override
  ImageElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    return copyWith(rect: scaleRectAround(rect, factorX, fy, anchor));
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'rect': {
          'left': rect.left,
          'top': rect.top,
          'width': rect.width,
          'height': rect.height,
        },
        'fit': fit.index,
        if (imageBytes != null) 'imageBase64': base64Encode(imageBytes!),
      };

  static ImageElement fromJson(Map<String, dynamic> json) {
    final r = (json['rect'] as Map?)?.cast<String, dynamic>();
    return ImageElement(
      id: json['id'] as String,
      layerId: json['layerId'] as String? ?? '',
      visible: json['visible'] as bool? ?? true,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      rect: r == null
          ? Rect.zero
          : Rect.fromLTWH(
              (r['left'] as num?)?.toDouble() ?? 0,
              (r['top'] as num?)?.toDouble() ?? 0,
              (r['width'] as num?)?.toDouble() ?? 0,
              (r['height'] as num?)?.toDouble() ?? 0,
            ),
      fit: BoxFit.values[json['fit'] as int? ?? 1],
      imageBytes: json['imageBase64'] is String
          ? base64Decode(json['imageBase64'] as String)
          : null,
    );
  }
}

/// 图片渲染器。
class ImageElementRenderer extends ElementRenderer<ImageElement> {
  @override
  void render(Canvas canvas, ImageElement element) {
    final image = element.image;
    if (image == null) {
      // 尚未解码：绘制占位框。
      canvas.drawRect(
        element.rect,
        Paint()..color = const ui.Color(0x14000000),
      );
      canvas.drawRect(
        element.rect,
        Paint()
          ..color = const ui.Color(0x66000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      return;
    }
    final fitted = applyBoxFit(
      element.fit,
      Size(image.width.toDouble(), image.height.toDouble()),
      element.rect.size,
    );
    final src = Alignment.center.inscribe(
      fitted.source,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    );
    final dst = Alignment.center.inscribe(fitted.destination, element.rect);
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}
