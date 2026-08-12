import 'package:flutter/material.dart';
import 'package:wenz_draw/wenz_draw.dart';

/// 图层面板：活跃选择 / 可见 / 锁定 / 透明度 / 排序 / 合并。
class LayerPanel extends StatelessWidget {
  const LayerPanel({super.key, required this.canvas, this.width = 240});

  final CanvasController canvas;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F8FA),
      elevation: 0,
      child: Container(
        width: width,
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: Color(0x11000000))),
        ),
        child: ListenableBuilder(
          listenable: canvas,
          builder: (context, _) {
            final layers = canvas.layers;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
                  child: Row(
                    children: [
                      const Text(
                        '图层',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.add, size: 18),
                        tooltip: '新建图层',
                        onPressed: () => canvas.addLayer(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: layers.length,
                    onReorder: canvas.reorderLayer,
                    itemBuilder: (context, index) {
                      final layer = layers[index];
                      final isActive = canvas.activeLayer?.id == layer.id;
                      final count = canvas.state
                          .elementsForLayer(layer.id)
                          .length;
                      return _LayerTile(
                        key: ValueKey(layer.id),
                        index: index,
                        layer: layer,
                        isActive: isActive,
                        count: count,
                        onTap: () => canvas.setActiveLayer(layer.id),
                        onToggleVisible: () =>
                            canvas.toggleLayerVisibility(layer.id),
                        onToggleLock: () => canvas.toggleLayerLock(layer.id),
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
                _LayerActions(canvas: canvas),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LayerTile extends StatelessWidget {
  const _LayerTile({
    super.key,
    required this.index,
    required this.layer,
    required this.isActive,
    required this.count,
    required this.onTap,
    required this.onToggleVisible,
    required this.onToggleLock,
  });

  final int index;
  final CanvasLayer layer;
  final bool isActive;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onToggleVisible;
  final VoidCallback onToggleLock;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        color: isActive ? const Color(0x1A1A73E8) : null,
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(Icons.drag_indicator, size: 16, color: Colors.black38),
              ),
            ),
            IconButton(
              icon: Icon(
                layer.isVisible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 16,
                color: layer.isVisible ? null : Colors.black26,
              ),
              tooltip: layer.isVisible ? '隐藏图层' : '显示图层',
              onPressed: onToggleVisible,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Text(
                '${layer.name} ($count)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: Icon(
                layer.isLocked ? Icons.lock_outline : Icons.lock_open_outlined,
                size: 14,
                color: layer.isLocked ? const Color(0xFFE53935) : Colors.black26,
              ),
              tooltip: layer.isLocked ? '解锁图层' : '锁定图层',
              onPressed: onToggleLock,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _LayerActions extends StatelessWidget {
  const _LayerActions({required this.canvas});

  final CanvasController canvas;

  @override
  Widget build(BuildContext context) {
    final active = canvas.activeLayer;
    final opacity = active?.opacity ?? 1.0;
    final mergeable = active != null &&
        canvas.layers.indexOf(active) > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Column(
        children: [
          Row(
            children: [
              const Text('不透明度', style: TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: opacity,
                  min: 0,
                  max: 1,
                  onChanged: active == null
                      ? null
                      : (v) => canvas.setLayerOpacity(active.id, v),
                ),
              ),
              Text(
                '${(opacity * 100).round()}%',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.call_merge, size: 16),
                  label: const Text('向下合并'),
                  onPressed: mergeable
                      ? () => canvas.mergeLayerDown(active.id)
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                tooltip: '删除图层',
                onPressed: active != null && canvas.layers.length > 1
                    ? () => canvas.removeLayer(active.id)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
