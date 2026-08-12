import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../canvas/canvas_controller.dart';
import '../gestures/canvas_gesture_handler.dart';
import '../tools/pan_tool.dart';
import 'canvas_event.dart';
import 'canvas_transform.dart';
import 'infinite_canvas_config.dart';
import 'infinite_canvas_controller.dart';
import 'infinite_canvas_painter.dart';
import 'minimap_widget.dart';
import 'zoom_controls_widget.dart';

/// 无限画布 Widget：渲染 + 手势 + 键盘 + 文本编辑浮层 + 上下文菜单。
///
/// ```dart
/// final canvasController = CanvasController();
/// final viewController = InfiniteCanvasController(
///   canvasController: canvasController,
/// );
/// InfiniteCanvasWidget(
///   controller: viewController,
///   config: const InfiniteCanvasConfig(showGrid: true),
/// )
/// ```
class InfiniteCanvasWidget extends StatefulWidget {
  const InfiniteCanvasWidget({
    super.key,
    required this.controller,
    this.config = const InfiniteCanvasConfig(),
    this.focusNode,
  });

  /// 视图控制器（内部引用核心画布控制器）。
  final InfiniteCanvasController controller;

  /// 画布配置。
  final InfiniteCanvasConfig config;

  /// 外部焦点节点（用于焦点管理/快捷键作用域）。
  final FocusNode? focusNode;

  @override
  State<InfiniteCanvasWidget> createState() => _InfiniteCanvasWidgetState();
}

class _InfiniteCanvasWidgetState extends State<InfiniteCanvasWidget>
    with SingleTickerProviderStateMixin {
  late final CanvasGestureHandler _handler;
  late final Ticker _flingTicker;
  final FocusNode _internalFocusNode = FocusNode(debugLabel: 'InfiniteCanvas');
  late final Listenable _repaintListenable;
  Size? _lastSize;

  InfiniteCanvasController get _view => widget.controller;
  CanvasController get _canvas => _view.canvasController;
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode;

  @override
  void initState() {
    super.initState();
    _handler = CanvasGestureHandler(view: _view, canvas: _canvas);
    _repaintListenable = Listenable.merge([_view, _canvas]);
    _flingTicker = createTicker(_onFlingTick);
    _view.addListener(_onViewControllerChanged);
    _onViewControllerChanged();
    // 应用初始变换。
    if (widget.config.initialTransform != CanvasTransform.identity) {
      _view.setTransform(widget.config.initialTransform);
    }
  }

  @override
  void dispose() {
    _view.removeListener(_onViewControllerChanged);
    _handler.cancelAll();
    _flingTicker.dispose();
    if (widget.focusNode == null) {
      _internalFocusNode.dispose();
    }
    super.dispose();
  }

  void _onViewControllerChanged() {
    if (!mounted) {
      return;
    }
    final flinging = _view.isFlinging;
    if (flinging && !_flingTicker.isActive) {
      _flingTicker.start();
    } else if (!flinging && _flingTicker.isActive) {
      _flingTicker.stop();
    }
  }

  void _onFlingTick(Duration elapsed) {
    _view.stepFling(elapsed);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (size != Size.zero && size != _lastSize) {
            _lastSize = size;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _view.setViewportSize(size);
              }
            });
          }
          return MouseRegion(
            cursor: _cursorForTool(),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _handler.handlePointerDown,
              onPointerMove: _handler.handlePointerMove,
              onPointerUp: _handler.handlePointerUp,
              onPointerCancel: _handler.handlePointerCancel,
              onPointerSignal: _handler.handlePointerSignal,
              onPointerPanZoomStart: _handler.handlePointerPanZoomStart,
              onPointerPanZoomUpdate: _handler.handlePointerPanZoomUpdate,
              onPointerPanZoomEnd: _handler.handlePointerPanZoomEnd,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: CustomPaint(
                        painter: InfiniteCanvasPainter(
                          view: _view,
                          canvas: _canvas,
                          config: widget.config,
                          repaint: _repaintListenable,
                        ),
                        isComplex: true,
                        willChange: true,
                      ),
                    ),
                  ),
                  Positioned.fill(child: _buildTextEditOverlay(context)),
                  Positioned.fill(child: _buildContextMenuHandler(context)),
                  if (widget.config.showMinimap)
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: MinimapWidget(view: _view, canvas: _canvas),
                    ),
                  if (widget.config.showZoomControls)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: ZoomControls(view: _view, canvas: _canvas),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  MouseCursor _cursorForTool() {
    if (_canvas.currentTool is PanTool) {
      return SystemMouseCursors.grab;
    }
    return MouseCursor.defer;
  }

  // ================= 文本编辑浮层 =================

  Widget _buildTextEditOverlay(BuildContext context) {
    return ListenableBuilder(
      listenable: _canvas,
      builder: (context, _) {
        final element = _canvas.editingElement;
        if (element == null) {
          return const SizedBox.shrink();
        }
        final screenPos = _view.worldToScreen(element.position);
        final width = math.max(
          140.0,
          element.bounds.width * _view.transform.scale + 16,
        );
        return Stack(
          children: [
            Positioned(
              left: screenPos.dx - 4,
              top: screenPos.dy - 6,
              child: _TextEditOverlay(
                initialText: element.text,
                style: element.style,
                width: width,
                onSubmit: (text) => _canvas.commitTextEdit(text),
                onCancel: _canvas.cancelTextEdit,
                onDone: () => _focusNode.requestFocus(),
              ),
            ),
          ],
        );
      },
    );
  }

  // ================= 上下文菜单 =================

  Widget _buildContextMenuHandler(BuildContext context) {
    return ListenableBuilder(
      listenable: _canvas,
      builder: (context, _) {
        final point = _canvas.contextMenuWorldPoint;
        if (point == null) {
          return const SizedBox.shrink();
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _canvas.contextMenuWorldPoint != point) {
            return;
          }
          _showContextMenu(context, point);
        });
        return const SizedBox.shrink();
      },
    );
  }

  Future<void> _showContextMenu(BuildContext context, Offset worldPoint) async {
    final screenPoint = _view.worldToScreen(worldPoint);
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox || !overlay.attached) {
      _canvas.clearContextMenu();
      return;
    }
    final position = RelativeRect.fromLTRB(
      screenPoint.dx,
      screenPoint.dy,
      overlay.size.width - screenPoint.dx,
      overlay.size.height - screenPoint.dy,
    );
    final action = await showMenu<_ContextAction>(
      context: context,
      position: position,
      items: const [
        PopupMenuItem(
          value: _ContextAction.duplicate,
          child: ListTile(
            leading: Icon(Icons.copy_outlined),
            title: Text('复制'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _ContextAction.front,
          child: ListTile(
            leading: Icon(Icons.vertical_align_top_outlined),
            title: Text('置于顶层'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _ContextAction.back,
          child: ListTile(
            leading: Icon(Icons.vertical_align_bottom_outlined),
            title: Text('置于底层'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _ContextAction.delete,
          child: ListTile(
            leading: Icon(Icons.delete_outline),
            title: Text('删除'),
            dense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
    if (!mounted) {
      return;
    }
    switch (action) {
      case _ContextAction.duplicate:
        _canvas.duplicateSelection();
      case _ContextAction.front:
        _canvas.bringToFront();
      case _ContextAction.back:
        _canvas.sendToBack();
      case _ContextAction.delete:
        _canvas.removeElements(_canvas.selectedElements.map((e) => e.id));
      case null:
        break;
    }
    _canvas.clearContextMenu();
  }

  // ================= 键盘 =================

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    // 修饰键状态始终更新（空格被消费）。
    final modifierConsumed = _handler.handleKeyEvent(event);

    if (_canvas.editingElementId != null) {
      return modifierConsumed
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      final isRepeat = event is KeyRepeatEvent;
      final ctrl = HardwareKeyboard.instance.isControlPressed;
      final shift = HardwareKeyboard.instance.isShiftPressed;

      // 方向键微调（允许按键重复）。
      if (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight) {
        if (_canvas.selectedElements.isEmpty) {
          return KeyEventResult.ignored;
        }
        _dispatchKeyEvent(event, key);
        return KeyEventResult.handled;
      }

      if (isRepeat) {
        return modifierConsumed
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }

      if (ctrl && key == LogicalKeyboardKey.keyZ) {
        if (shift && _canvas.canRedo) {
          _canvas.redo();
        } else if (_canvas.canUndo) {
          _canvas.undo();
        }
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyY) {
        if (_canvas.canRedo) {
          _canvas.redo();
        }
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyA) {
        _canvas.selectAll();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyD) {
        _canvas.duplicateSelection();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.equal) {
        _view.zoomIn();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.minus) {
        _view.zoomOut();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.digit0) {
        _view.resetView();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.delete ||
          key == LogicalKeyboardKey.backspace) {
        final ids = _canvas.selectedElements.map((e) => e.id).toList();
        if (ids.isNotEmpty) {
          _canvas.removeElements(ids);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      }
      if (key == LogicalKeyboardKey.escape) {
        if (_canvas.contextMenuWorldPoint != null) {
          _canvas.clearContextMenu();
        } else {
          _canvas.deselectAll();
        }
        return KeyEventResult.handled;
      }
    }

    return modifierConsumed
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void _dispatchKeyEvent(KeyEvent event, LogicalKeyboardKey key) {
    final transform = _view.transform;
    _canvas.handleEvent(CanvasKeyEvent(
      screenPoint: Offset.zero,
      worldPoint: _view.screenToWorld(Offset.zero),
      transform: transform,
      pointerCount: 0,
      timeStamp: event.timeStamp,
      shiftPressed: _handler.shiftPressed,
      ctrlPressed: _handler.ctrlPressed,
      altPressed: _handler.altPressed,
      key: key,
      isKeyDown: event is KeyDownEvent,
    ));
  }
}

enum _ContextAction { duplicate, front, back, delete }

/// 文本编辑浮层：与元素样式一致的 TextField。
class _TextEditOverlay extends StatefulWidget {
  const _TextEditOverlay({
    required this.initialText,
    required this.style,
    required this.width,
    required this.onSubmit,
    required this.onCancel,
    required this.onDone,
  });

  final String initialText;
  final TextStyle style;
  final double width;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  @override
  State<_TextEditOverlay> createState() => _TextEditOverlayState();
}

class _TextEditOverlayState extends State<_TextEditOverlay> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit() {
    final text = _controller.text;
    if (text.isEmpty) {
      widget.onCancel();
    } else {
      widget.onSubmit(text);
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      child: TextField(
        controller: _controller,
        autofocus: true,
        style: widget.style,
        maxLines: null,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          border: InputBorder.none,
        ),
        onSubmitted: (_) => _commit(),
        onTapOutside: (_) => _commit(),
      ),
    );
  }
}
