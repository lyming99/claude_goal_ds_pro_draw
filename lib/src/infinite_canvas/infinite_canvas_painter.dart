import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../canvas/canvas_controller.dart';
import '../elements/canvas_element.dart';
import '../elements/element_registry.dart';
import '../layers/canvas_layer.dart';
import '../rendering/grid_renderer.dart';
import '../rendering/selection_renderer.dart';
import '../rendering/viewport_culling.dart';
import 'infinite_canvas_config.dart';
import 'infinite_canvas_controller.dart';

/// 无限画布主渲染器（CustomPainter）。
///
/// 渲染管线（SPEC 七）：
/// 1. 背景色 → 2. 自适应网格（屏幕空间）→ 3. 应用视图变换 →
/// 4. 可见图层（离屏 Picture 缓存 + 视锥剔除 + LOD）→
/// 5. 预览元素 → 6. 工具预览 → 7. 框选矩形 →
/// restore → 8. 选中装饰（屏幕空间恒定像素）→ 9. 缩放指示。
class InfiniteCanvasPainter extends CustomPainter {
  InfiniteCanvasPainter({
    required this.view,
    required this.canvas,
    required this.config,
    super.repaint,
  });

  final InfiniteCanvasController view;
  final CanvasController canvas;
  final InfiniteCanvasConfig config;

  /// LOD 候选元素类型（极小缩放时以色块替代细节）。
  static const Set<String> _lodCandidateTypes = {'path', 'text', 'image'};

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final canvasController = this.canvas;
    final state = canvasController.state;
    final transform = view.transform;

    // 1. 背景。
    canvas.drawColor(config.backgroundColor, BlendMode.src);
    if (view.viewportSize == null) {
      return;
    }

    // 2. 网格（屏幕空间计算，自适应密度）。
    if (config.showGrid) {
      GridRenderer.paint(
        canvas,
        size,
        transform,
        type: config.gridType,
        color: config.gridColor,
        baseSize: config.gridBaseSize,
      );
    }

    final visibleRect = view.visibleWorldRect;

    // 3. 应用视图变换。
    canvas.save();
    canvas.translate(transform.offset.dx, transform.offset.dy);
    canvas.scale(transform.scale);

    // 4. 图层（从底到顶）。
    final lod = config.enableLod && transform.scale < config.lodScaleThreshold;
    for (final layer in state.layers) {
      if (!layer.isVisible) {
        continue;
      }
      final layerElements = state.elementsForLayer(layer.id);
      if (layerElements.isEmpty) {
        continue;
      }
      if (!layer.isDirty && layer.cachedPicture != null) {
        _drawPicture(canvas, layer.cachedPicture!, layer);
        continue;
      }
      // 4b. 视锥剔除 + 渲染进离屏 Picture 缓存。
      final recorder = ui.PictureRecorder();
      final layerCanvas = Canvas(recorder);
      final visible = ViewportCulling.cull(
        layerElements,
        visibleRect,
        canvasController.elementManager.spatialIndex,
      );
      for (final element in visible) {
        if (lod && _lodCandidateTypes.contains(element.type)) {
          _paintLodPlaceholder(layerCanvas, element);
        } else {
          paintElement(layerCanvas, element);
        }
      }
      final picture = recorder.endRecording();
      layer.cache(picture);
      _drawPicture(canvas, picture, layer);
    }

    // 5. 预览元素（移动中的选中元素副本）。
    final previewElements = canvasController.previewElements;
    if (previewElements != null) {
      for (final element in previewElements) {
        paintElement(canvas, element);
      }
    }
    final previewElement = canvasController.previewElement;
    if (previewElement != null) {
      paintElement(canvas, previewElement);
    }

    // 6. 工具实时预览。
    canvasController.currentTool?.paintPreview(canvas, size, transform);

    // 7. 框选矩形。
    final marquee = canvasController.marqueeRect;
    if (marquee != null) {
      canvas.drawRect(
        marquee,
        Paint()
          ..color = SelectionRenderer.selectionColor.withValues(alpha: 0.08),
      );
      canvas.drawRect(
        marquee,
        Paint()
          ..color = SelectionRenderer.selectionColor.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0 / transform.scale,
      );
    }

    canvas.restore();

    // 8. 选中装饰（屏幕空间，手柄恒定像素）。
    final selected = canvasController.selectedElements;
    if (selected.isNotEmpty) {
      final union = SelectionRenderer.unionBounds(selected);
      SelectionRenderer.paint(
        canvas,
        union,
        transform,
        showHandles: selected.length == 1,
      );
    }
    final editingElement = canvasController.editingElement;
    if (editingElement != null) {
      SelectionRenderer.paint(
        canvas,
        editingElement.bounds,
        transform,
        showHandles: false,
        dashed: true,
      );
    }

    // 9. 缩放指示。
    if (config.showZoomIndicator) {
      _paintZoomIndicator(canvas, size, transform.scale);
    }
  }

  /// 绘制带透明度/混合模式的图层 Picture。
  void _drawPicture(Canvas canvas, ui.Picture picture, CanvasLayer layer) {
    if (layer.opacity >= 1.0 && layer.blendMode == BlendMode.srcOver) {
      canvas.drawPicture(picture);
      return;
    }
    canvas.saveLayer(
      null,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: layer.opacity)
        ..blendMode = layer.blendMode,
    );
    canvas.drawPicture(picture);
    canvas.restore();
  }

  /// LOD 占位：极小缩放时以半透明色块替代复杂细节。
  void _paintLodPlaceholder(Canvas canvas, CanvasElement element) {
    final bounds = element.bounds;
    if (bounds.isEmpty) {
      return;
    }
    canvas.drawRect(
      bounds,
      Paint()
        ..color = const Color(0xFF607D8B).withValues(alpha: 0.18 * element.opacity),
    );
  }

  /// 缩放百分比指示（右下角小徽标）。
  void _paintZoomIndicator(Canvas canvas, Size size, double scale) {
    final label = '${(scale * 100).round()}%';
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final boxWidth = textPainter.width + 16;
    const boxHeight = 24.0;
    final rect = Rect.fromLTWH(
      size.width - boxWidth - 12,
      size.height - boxHeight - 12,
      boxWidth,
      boxHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()..color = const Color(0xCCFFFFFF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()
        ..color = const Color(0x22000000)
        ..style = PaintingStyle.stroke,
    );
    textPainter.paint(
      canvas,
      Offset(rect.left + 8, rect.top + (boxHeight - textPainter.height) / 2),
    );
  }

  @override
  bool shouldRepaint(InfiniteCanvasPainter oldDelegate) =>
      oldDelegate.view != view ||
      oldDelegate.canvas != canvas ||
      oldDelegate.config != config ||
      oldDelegate.view.transform != view.transform ||
      oldDelegate.canvas.revision != canvas.revision;
}
