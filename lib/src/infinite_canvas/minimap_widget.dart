import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import 'canvas_transform.dart';
import 'infinite_canvas_controller.dart';

/// 小地图：内容缩略图 + 视口矩形；拖动/点击导航。
class MinimapWidget extends StatelessWidget {
  const MinimapWidget({
    super.key,
    required this.view,
    required this.canvas,
    this.width = 180,
    this.height = 120,
    this.backgroundColor = const Color(0xE6FFFFFF),
  });

  /// 视图控制器。
  final InfiniteCanvasController view;

  /// 画布控制器。
  final CanvasController canvas;

  /// 小地图尺寸。
  final double width;
  final double height;

  /// 背景色。
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([view, canvas]),
      builder: (context, _) {
        final content = canvas.contentBounds;
        final scale = _contentScale(content);
        return GestureDetector(
          onPanUpdate: (details) {
            if (scale <= 0) {
              return;
            }
            view.pan(details.delta / scale);
          },
          onTapDown: (details) {
            final content = canvas.contentBounds;
            if (content == null || scale <= 0) {
              return;
            }
            final world = _localToWorld(details.localPosition, content, scale);
            final viewport = view.viewportSize;
            if (viewport == null) {
              return;
            }
            final t = view.transform;
            view.setTransform(CanvasTransform(
              scale: t.scale,
              offset: viewport.center(Offset.zero) - world * t.scale,
            ));
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0x22000000)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: SizedBox(
              width: width,
              height: height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: CustomPaint(
                  painter: _MinimapPainter(view: view, canvas: canvas),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  double _contentScale(Rect? content) {
    if (content == null || content.isEmpty) {
      return 0;
    }
    const padding = 10.0;
    return math.min(
      (width - padding * 2) / content.width,
      (height - padding * 2) / content.height,
    );
  }

  Offset _localToWorld(Offset local, Rect content, double scale) {
    final contentSize = content.size * scale;
    final contentOffset = Offset(
      (width - contentSize.width) / 2,
      (height - contentSize.height) / 2,
    );
    return content.topLeft + (local - contentOffset) / scale;
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter({required this.view, required this.canvas});

  final InfiniteCanvasController view;
  final CanvasController canvas;

  @override
  void paint(Canvas canvas, Size size) {
    final content = this.canvas.contentBounds;
    if (content == null || content.isEmpty) {
      _paintEmpty(canvas, size);
      return;
    }
    const padding = 10.0;
    final scale = math.min(
      (size.width - padding * 2) / content.width,
      (size.height - padding * 2) / content.height,
    );
    final contentSize = content.size * scale;
    final contentOffset = Offset(
      (size.width - contentSize.width) / 2,
      (size.height - contentSize.height) / 2,
    );
    Offset toLocal(Offset world) =>
        contentOffset + (world - content.topLeft) * scale;
    Rect toLocalRect(Rect world) => Rect.fromPoints(
          toLocal(world.topLeft),
          toLocal(world.bottomRight),
        );

    // 内容底框。
    canvas.drawRect(
      contentOffset & contentSize,
      Paint()..color = const Color(0x0A000000),
    );

    // 元素缩略（数量过多时降级为内容框）。
    final elements = this.canvas.state.elements.values;
    if (elements.length <= 400) {
      final paint = Paint()..color = const Color(0x55000000);
      for (final element in elements) {
        if (!element.visible) {
          continue;
        }
        final rect = toLocalRect(element.bounds);
        if (rect.width < 1 && rect.height < 1) {
          canvas.drawCircle(rect.center, 1.0, paint);
        } else {
          canvas.drawRect(rect, paint);
        }
      }
    }

    // 视口矩形。
    final visible = view.visibleWorldRect;
    final viewportRect = toLocalRect(visible);
    canvas.drawRect(
      viewportRect,
      Paint()..color = const Color(0x331A73E8),
    );
    canvas.drawRect(
      viewportRect,
      Paint()
        ..color = const Color(0xFF1A73E8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _paintEmpty(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '无内容',
        style: TextStyle(fontSize: 11, color: Color(0x88000000)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height - textPainter.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter oldDelegate) =>
      oldDelegate.view.transform != view.transform ||
      oldDelegate.canvas.revision != canvas.revision;
}
