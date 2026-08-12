import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wenz_draw/wenz_draw.dart';

import '../file_export.dart';

/// 工具栏：工具切换 / 颜色 / 线宽 / 撤销重做 / 导入导出。
class CanvasToolBar extends StatelessWidget {
  const CanvasToolBar({
    super.key,
    required this.canvas,
    required this.view,
    required this.onInsertImage,
    required this.onToggleLayers,
    this.showLayersPanel = false,
  });

  final CanvasController canvas;
  final InfiniteCanvasController view;
  final VoidCallback onInsertImage;
  final VoidCallback onToggleLayers;
  final bool showLayersPanel;

  static const List<Color> _palette = [
    Color(0xFF1A1A1A),
    Color(0xFFE53935),
    Color(0xFFFB8C00),
    Color(0xFFFDD835),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
    Color(0xFF6D4C41),
    Color(0xFF90A4AE),
    Color(0xFFFFFFFF),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 2,
      color: const Color(0xFFF7F8FA),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 48,
          child: ListenableBuilder(
            listenable: canvas,
            builder: (context, _) {
              final activeToolId = canvas.currentTool?.id;
              final allTools = canvas.toolManager.tools;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    for (final tool in allTools) _toolButton(tool, activeToolId),
                    const _Divider(),
                    _iconButton(
                      icon: Icons.undo,
                      tooltip: '撤销 (Ctrl+Z)',
                      enabled: canvas.canUndo,
                      onPressed: canvas.undo,
                    ),
                    _iconButton(
                      icon: Icons.redo,
                      tooltip: '重做 (Ctrl+Y)',
                      enabled: canvas.canRedo,
                      onPressed: canvas.redo,
                    ),
                    _iconButton(
                      icon: Icons.delete_outline,
                      tooltip: '删除选中 (Delete)',
                      enabled: canvas.selectedElements.isNotEmpty,
                      onPressed: () => canvas
                          .removeElements(canvas.selectedElements.map((e) => e.id)),
                    ),
                    _iconButton(
                      icon: Icons.copy_outlined,
                      tooltip: '复制选中 (Ctrl+D)',
                      enabled: canvas.selectedElements.isNotEmpty,
                      onPressed: canvas.duplicateSelection,
                    ),
                    const _Divider(),
                    _colorDots(),
                    _widthPicker(context),
                    const _Divider(),
                    _iconButton(
                      icon: Icons.image_outlined,
                      tooltip: '插入图片',
                      onPressed: onInsertImage,
                    ),
                    _iconButton(
                      icon: Icons.save_outlined,
                      tooltip: '导出 JSON',
                      onPressed: () => _exportJson(context),
                    ),
                    _iconButton(
                      icon: Icons.photo_outlined,
                      tooltip: '导出 PNG',
                      onPressed: () => _exportPng(context),
                    ),
                    _iconButton(
                      icon: Icons.layers_outlined,
                      tooltip: '图层面板',
                      selected: showLayersPanel,
                      onPressed: onToggleLayers,
                    ),
                    _iconButton(
                      icon: Icons.delete_sweep_outlined,
                      tooltip: '清空画布',
                      onPressed: () => _confirmClear(context),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _toolButton(CanvasTool tool, String? activeToolId) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: IconButton(
        icon: Icon(tool.icon, size: 22),
        isSelected: tool.id == activeToolId,
        selectedIcon: Icon(tool.icon, size: 22, color: const Color(0xFF1A73E8)),
        tooltip: tool.name,
        onPressed: () => canvas.setTool(tool.id),
      ),
    );
  }

  Widget _iconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool enabled = true,
    bool selected = false,
  }) {
    return IconButton(
      icon: Icon(
        icon,
        size: 20,
        color: enabled
            ? (selected ? const Color(0xFF1A73E8) : null)
            : Colors.black26,
      ),
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
    );
  }

  Widget _colorDots() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          for (final color in _palette)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => canvas.updateBrushSettings(
                  canvas.brushSettings.copyWith(color: color),
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: canvas.brushSettings.color == color
                          ? const Color(0xFF1A73E8)
                          : Colors.black12,
                      width: canvas.brushSettings.color == color ? 2.5 : 1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _widthPicker(BuildContext context) {
    return PopupMenuButton<double>(
      tooltip: '线宽',
      initialValue: canvas.brushSettings.width,
      onSelected: (width) => canvas.updateBrushSettings(
        canvas.brushSettings.copyWith(width: width),
      ),
      itemBuilder: (context) => [
        for (final width in const [1.0, 2.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0])
          PopupMenuItem(
            value: width,
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  height: 14,
                  child: Center(
                    child: Container(
                      height: width.clamp(1, 12),
                      width: 40,
                      color: canvas.brushSettings.color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${width.toInt()} px'),
              ],
            ),
          ),
      ],
      child: Container(
        width: 40,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '${canvas.brushSettings.width.toInt()}',
          style: const TextStyle(fontSize: 13),
        ),
      ),
    );
  }

  Future<void> _exportJson(BuildContext context) async {
    final json = CanvasSerializer.toJson(
      canvas,
      transform: view.transform,
    );
    final bytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(json),
    );
    final path = await saveFile(
      'wenz_draw_${DateTime.now().millisecondsSinceEpoch}.json',
      bytes,
      mimeType: 'application/json',
    );
    await Clipboard.setData(
      ClipboardData(text: const JsonEncoder().convert(json)),
    );
    if (context.mounted) {
      _snack(context, path == null ? 'JSON 已复制到剪贴板' : '已保存: $path');
    }
  }

  Future<void> _exportPng(BuildContext context) async {
    final bytes = await PngExporter.export(
      canvas.elements,
      background: const ui.Color(0xFFFFFFFF),
    );
    final path = await saveFile(
      'wenz_draw_${DateTime.now().millisecondsSinceEpoch}.png',
      bytes,
      mimeType: 'image/png',
    );
    if (context.mounted) {
      _snack(context, path == null ? 'PNG 已下载' : '已保存: $path');
    }
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空画布？'),
        content: const Text('所有元素将被删除（可通过撤销恢复）。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      canvas.clear();
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ));
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 26,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: Colors.black12,
      );
}
