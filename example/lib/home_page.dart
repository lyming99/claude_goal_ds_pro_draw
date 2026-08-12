import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:wenz_draw/wenz_draw.dart';

import 'star_tool.dart';
import 'widgets/canvas_tool_bar.dart';
import 'widgets/layer_panel.dart';

/// 示例主页：工具栏 + 无限画布 + 图层面板。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final CanvasController _canvas = CanvasController();
  late final InfiniteCanvasController _view =
      InfiniteCanvasController(canvasController: _canvas);
  bool _showLayersPanel = true;

  @override
  void initState() {
    super.initState();
    // 注册自定义星形元素/工具（演示扩展能力）。
    registerStarDemo(_canvas);
    _setupDemoContent();
  }

  @override
  void dispose() {
    _view.dispose();
    _canvas.dispose();
    super.dispose();
  }

  /// 初始演示内容：各类元素 + 自适应视图。
  void _setupDemoContent() {
    final layerId = _canvas.activeLayerId;
    const purple = Color(0xFF8E24AA);
    const blue = Color(0xFF1E88E5);

    _canvas.addElement(RectElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      rect: const Rect.fromLTWH(-260, -140, 220, 120),
      borderRadius: 12,
      stroke: const PaintStyle(color: blue, strokeWidth: 3),
      fill: const PaintStyle(color: Color(0x331E88E5)),
    ));
    _canvas.addElement(EllipseElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      rect: const Rect.fromLTWH(80, -120, 160, 100),
      stroke: const PaintStyle(color: purple, strokeWidth: 3),
      fill: const PaintStyle(color: Color(0x338E24AA)),
    ));
    _canvas.addElement(ArrowElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      start: const Offset(-160, 20),
      end: const Offset(120, -20),
      style: const PaintStyle(color: Color(0xFFE53935), strokeWidth: 3),
    ));
    _canvas.addElement(TextElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      position: const Offset(-250, -40),
      text: '无限画布 · wenz_draw',
      style: const TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: Color(0xFF1A1A1A),
      ),
    ));
    _canvas.addElement(PathElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      points: [
        for (var i = 0; i <= 40; i++)
          PathPoint(
            position: Offset(
              -200 + i * 8,
              140 + math.sin(i / 4) * 40,
            ),
            pressure: 0.4 + 0.6 * (math.sin(i / 3).abs()),
          ),
      ],
      style: const PaintStyle(color: Color(0xFF43A047), strokeWidth: 3),
    ));
    _canvas.addElement(StarElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      center: const Offset(240, 150),
      outerRadius: 60,
      stroke: const PaintStyle(color: Color(0xFFFB8C00), strokeWidth: 3),
      fill: const PaintStyle(color: Color(0x33FB8C00)),
    ));
    _canvas.addElement(TextElement(
      id: UuidGenerator.generate(),
      layerId: layerId,
      position: const Offset(40, 260),
      text: '拖拽绘制 · 滚轮/空格平移 · Ctrl+滚轮缩放 · 双击文本编辑',
      style: const TextStyle(fontSize: 14, color: Color(0x88000000)),
    ));

    // 异步生成演示图片。
    _insertDemoImage();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bounds = _canvas.contentBounds;
      if (bounds != null) {
        _view.zoomToFit(bounds, padding: 80);
      }
    });
  }

  Future<void> _insertDemoImage() async {
    const size = 160.0;
    // 离屏绘制渐变图 → 解码为 ui.Image（演示 ImageElement 异步路径）。
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const rect = Rect.fromLTWH(0, 0, size, size);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFE53935)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      24,
      Paint()..color = const Color(0xCCFFFFFF),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    if (!mounted) {
      image.dispose();
      return;
    }
    _canvas.addElement(ImageElement(
      id: UuidGenerator.generate(),
      layerId: _canvas.activeLayerId,
      rect: const Rect.fromLTWH(-300, 220, size, size),
      image: image,
      fit: BoxFit.contain,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          CanvasToolBar(
            canvas: _canvas,
            view: _view,
            showLayersPanel: _showLayersPanel,
            onInsertImage: _insertDemoImage,
            onToggleLayers: () =>
                setState(() => _showLayersPanel = !_showLayersPanel),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: InfiniteCanvasWidget(
                    controller: _view,
                    config: const InfiniteCanvasConfig(
                      showGrid: true,
                      gridType: GridType.dots,
                      backgroundColor: Color(0xFFFBFBFB),
                      showMinimap: true,
                      showZoomControls: true,
                    ),
                  ),
                ),
                if (_showLayersPanel) LayerPanel(canvas: _canvas),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
