import 'package:flutter/material.dart';

import '../canvas/canvas_controller.dart';
import 'infinite_canvas_controller.dart';

/// 缩放控制面板：- / 百分比 / + / 适应内容。
class ZoomControls extends StatelessWidget {
  const ZoomControls({
    super.key,
    required this.view,
    required this.canvas,
  });

  /// 视图控制器。
  final InfiniteCanvasController view;

  /// 画布控制器。
  final CanvasController canvas;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: view,
      builder: (context, _) {
        final percent = '${(view.transform.scale * 100).round()}%';
        return DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xE6FFFFFF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x22000000)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                onPressed: view.zoomOut,
                tooltip: '缩小 (Ctrl+-)',
                visualDensity: VisualDensity.compact,
              ),
              InkWell(
                onTap: () {
                  final bounds = canvas.contentBounds;
                  if (bounds != null) {
                    view.zoomToFit(bounds);
                  } else {
                    view.resetView();
                  }
                },
                child: SizedBox(
                  width: 48,
                  child: Text(
                    percent,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                onPressed: view.zoomIn,
                tooltip: '放大 (Ctrl+=)',
                visualDensity: VisualDensity.compact,
              ),
              Container(
                width: 1,
                height: 20,
                color: const Color(0x22000000),
              ),
              IconButton(
                icon: const Icon(Icons.fit_screen_outlined, size: 18),
                onPressed: () {
                  final bounds = canvas.contentBounds;
                  if (bounds != null) {
                    view.zoomToFit(bounds);
                  }
                },
                tooltip: '适应内容',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        );
      },
    );
  }
}
