import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../canvas/canvas_controller.dart';
import '../infinite_canvas/canvas_event.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../infinite_canvas/infinite_canvas_controller.dart';
import 'gesture_resolver.dart';

/// 交互模式。
enum InteractionMode { idle, tool, pan, pinch }

/// 统一手势处理：原始指针 → 捏合/平移/工具事件分发。
///
/// 设计要点（SPEC D11）：
/// - 基于 Listener 原始指针，自行管理多指捏合数学，规避
///   ScaleGestureRecognizer 累计 scale 语义陷阱；
/// - 双指始终优先于工具手势（工具手势被取消并提交）；
/// - 空格 / 中键 / PanTool → 平移；工具不消费的按下 → 回退平移；
/// - 合成单击/双击/长按事件；平移结束时按速度触发惯性滚动。
class CanvasGestureHandler {
  CanvasGestureHandler({required this.view, required this.canvas});

  /// 视图控制器。
  final InfiniteCanvasController view;

  /// 画布控制器。
  final CanvasController canvas;

  /// 手势冲突解决器。
  final GestureResolver resolver = GestureResolver();

  // ---- 修饰键状态 ----
  bool ctrlPressed = false;
  bool shiftPressed = false;
  bool altPressed = false;

  bool get spacePressed => resolver.spacePressed;

  InteractionMode _mode = InteractionMode.idle;

  /// 指针位置表（全局坐标）。
  final Map<int, Offset> _pointers = {};

  // ---- 捏合状态 ----
  double _pinchStartSpan = 0;
  Offset _pinchStartFocal = Offset.zero;
  CanvasTransform _pinchStartTransform = CanvasTransform.identity;
  CanvasTransform? _panZoomStartTransform;

  // ---- 平移状态 ----
  Offset _lastPanPosition = Offset.zero;
  final List<(Duration, Offset)> _velocitySamples = [];
  static const int _maxVelocitySamples = 16;
  static const Duration _velocityWindow = Duration(milliseconds: 120);
  static const double _flingMinVelocity = 250.0; // px/s

  // ---- 单击 / 双击 / 长按 ----
  Offset _downScreenPosition = Offset.zero;
  Duration? _downTime;
  bool _longPressFired = false;
  Timer? _longPressTimer;
  Offset? _lastTapPosition;
  Duration? _lastTapTime;
  static const double _tapSlop = 6.0; // px
  static const Duration _tapMaxDuration = Duration(milliseconds: 400);
  static const Duration _doubleTapWindow = Duration(milliseconds: 300);
  static const double _doubleTapMaxDistance = 40.0;

  // ---- 节流 ----
  Duration? _lastMoveTime;
  static const Duration _moveThrottle = Duration(milliseconds: 8);

  // ---- 最后已知工具指针位置（捏合抢占时合成抬起用） ----
  Offset? _lastToolScreen;
  Offset? _lastToolWorld;
  Duration? _lastToolTime;

  // ================= 指针按下 =================

  void handlePointerDown(PointerDownEvent event) {
    resolver.activePointers.add(event.pointer);
    _pointers[event.pointer] = event.position;

    if (_pointers.length == 2) {
      // 第二根手指落下：取消（提交）当前工具手势，切换为捏合。
      _endToolGesture(commit: true);
      _beginPinch();
      return;
    }
    if (_pointers.length > 2) {
      return;
    }

    _downScreenPosition = event.localPosition;
    _downTime = event.timeStamp;
    _longPressFired = false;
    _lastMoveTime = null;
    _velocitySamples.clear();
    _lastToolScreen = event.localPosition;
    _lastToolWorld = view.screenToWorld(event.localPosition);
    _lastToolTime = event.timeStamp;

    final gesture = resolver.resolve(event);
    final toolWantsView = canvas.currentTool?.consumesViewGestures ?? false;
    if (gesture == GestureType.temporaryPan ||
        event.buttons == kMiddleMouseButton ||
        toolWantsView) {
      _beginPan(event.localPosition);
      return;
    }
    if (event.buttons == kSecondaryMouseButton) {
      // 右键：请求上下文菜单（桌面端惯例）。
      canvas.requestContextMenu(view.screenToWorld(event.localPosition));
      return;
    }

    final result = canvas.handleEvent(_downEvent(event));
    if (result.isConsumed) {
      _mode = InteractionMode.tool;
      _startLongPressTimer(event);
    } else {
      // 工具未消费 → 回退为画布平移（方案 Level 3）。
      _beginPan(event.localPosition);
    }
  }

  CanvasPointerDownEvent _downEvent(PointerDownEvent event) =>
      CanvasPointerDownEvent(
        screenPoint: event.localPosition,
        worldPoint: view.screenToWorld(event.localPosition),
        transform: view.transform,
        pointerCount: _pointers.length,
        timeStamp: event.timeStamp,
        shiftPressed: shiftPressed,
        ctrlPressed: ctrlPressed,
        altPressed: altPressed,
        pressure: event.pressure,
        buttons: event.buttons,
        kind: event.kind,
      );

  void _beginPinch() {
    _mode = InteractionMode.pinch;
    final positions = _pointers.values.toList();
    final p0 = positions[0];
    final p1 = positions[1];
    _pinchStartSpan = (p1 - p0).distance;
    _pinchStartFocal = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
    _pinchStartTransform = view.transform;
  }

  void _beginPan(Offset position) {
    _mode = InteractionMode.pan;
    _lastPanPosition = position;
    _velocitySamples.clear();
  }

  // ================= 指针移动 =================

  void handlePointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) {
      return;
    }
    _pointers[event.pointer] = event.position;

    // 节流：过滤高频指针事件（>120Hz 设备）。
    // 仅当时间戳严格递增且间隔小于阈值时跳过（时间戳相同或回退时放行，
    // 保证测试环境与合成事件的正确性）。
    final lastMove = _lastMoveTime;
    if (lastMove != null &&
        event.timeStamp > lastMove &&
        event.timeStamp - lastMove < _moveThrottle) {
      return;
    }
    _lastMoveTime = event.timeStamp;

    switch (_mode) {
      case InteractionMode.pinch:
        _updatePinch();
      case InteractionMode.pan:
        _updatePan(event.localPosition, event.timeStamp);
      case InteractionMode.tool:
        _updateTool(event);
      case InteractionMode.idle:
        break;
    }
  }

  void _updatePinch() {
    final positions = _pointers.values.toList();
    if (positions.length < 2 || _pinchStartSpan <= 0) {
      return;
    }
    final p0 = positions[0];
    final p1 = positions[1];
    final span = (p1 - p0).distance;
    final focal = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
    final newScale = (_pinchStartTransform.scale * span / _pinchStartSpan)
        .clamp(CanvasTransform.minScale, CanvasTransform.maxScale)
        .toDouble();
    // 起始焦点下的世界点跟随当前焦点（平移）+ 按跨度缩放。
    final focalWorld = _pinchStartTransform.screenToWorld(_pinchStartFocal);
    view.setTransform(CanvasTransform(
      scale: newScale,
      offset: focal - focalWorld * newScale,
    ));
  }

  void _updatePan(Offset position, Duration time) {
    final delta = position - _lastPanPosition;
    view.pan(delta);
    _velocitySamples.add((time, delta));
    if (_velocitySamples.length > _maxVelocitySamples) {
      _velocitySamples.removeAt(0);
    }
    _lastPanPosition = position;
  }

  void _updateTool(PointerMoveEvent event) {
    _lastToolScreen = event.localPosition;
    _lastToolWorld = view.screenToWorld(event.localPosition);
    _lastToolTime = event.timeStamp;
    canvas.handleEvent(CanvasPointerMoveEvent(
      screenPoint: event.localPosition,
      worldPoint: _lastToolWorld!,
      transform: view.transform,
      pointerCount: _pointers.length,
      timeStamp: event.timeStamp,
      shiftPressed: shiftPressed,
      ctrlPressed: ctrlPressed,
      altPressed: altPressed,
      pressure: event.pressure,
      delta: event.delta,
    ));
  }

  // ================= 指针抬起 / 取消 =================

  void handlePointerUp(PointerUpEvent event) {
    resolver.activePointers.remove(event.pointer);
    _pointers.remove(event.pointer);
    _lastMoveTime = null;

    switch (_mode) {
      case InteractionMode.pinch:
        if (_pointers.length < 2) {
          // 剩余手指不再恢复工具手势，等待其抬起。
          _mode = InteractionMode.idle;
        }
      case InteractionMode.pan:
        _mode = InteractionMode.idle;
        _startFlingIfFast();
      case InteractionMode.tool:
        _endToolGesture(commit: true, event: event);
        _mode = InteractionMode.idle;
        _detectTap(event);
      case InteractionMode.idle:
        break;
    }
  }

  void handlePointerCancel(PointerCancelEvent event) {
    resolver.activePointers.remove(event.pointer);
    _pointers.remove(event.pointer);
    if (_mode == InteractionMode.tool) {
      _endToolGesture(commit: true);
      _mode = InteractionMode.idle;
    } else if (_mode == InteractionMode.pinch && _pointers.length < 2) {
      _mode = InteractionMode.idle;
    } else if (_mode == InteractionMode.pan) {
      _mode = InteractionMode.idle;
    }
  }

  /// 结束工具手势：分发合成抬起事件（[commit] 为 true 时工具提交形状，
  /// 用于第二指抢占场景——已画内容保留）。
  void _endToolGesture({required bool commit, PointerUpEvent? event}) {
    _cancelLongPressTimer();
    if (_mode != InteractionMode.tool) {
      return;
    }
    final screen = event?.localPosition ?? _lastToolScreen ?? Offset.zero;
    final world = event != null
        ? view.screenToWorld(event.localPosition)
        : (_lastToolWorld ?? Offset.zero);
    canvas.handleEvent(CanvasPointerUpEvent(
      screenPoint: screen,
      worldPoint: world,
      transform: view.transform,
      pointerCount: _pointers.length,
      timeStamp: event?.timeStamp ?? _lastToolTime ?? Duration.zero,
      shiftPressed: shiftPressed,
      ctrlPressed: ctrlPressed,
      altPressed: altPressed,
      canceled: !commit,
    ));
  }

  // ================= 滚轮 / 触控板 =================

  void handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) {
      return;
    }
    final position = event.localPosition;
    if (ctrlPressed) {
      // Ctrl + 滚轮 → 焦点缩放。
      final factor = math.exp(-event.scrollDelta.dy * 0.0015);
      view.zoomTo(view.transform.scale * factor, focalPoint: position);
    } else {
      // 裸滚轮 → 平移。
      view.pan(Offset(-event.scrollDelta.dx, -event.scrollDelta.dy));
    }
  }

  void handlePointerPanZoomStart(PointerPanZoomStartEvent event) {
    _panZoomStartTransform = view.transform;
  }

  void handlePointerPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    final start = _panZoomStartTransform ?? view.transform;
    final newScale = (start.scale * event.scale)
        .clamp(CanvasTransform.minScale, CanvasTransform.maxScale)
        .toDouble();
    final focal = event.localPosition;
    final focalWorld = start.screenToWorld(focal);
    view.setTransform(CanvasTransform(
      scale: newScale,
      offset: focal - focalWorld * newScale + event.pan,
    ));
  }

  void handlePointerPanZoomEnd(PointerPanZoomEndEvent event) {
    _panZoomStartTransform = null;
  }

  // ================= 键盘 =================

  /// 更新修饰键状态；返回是否消费该按键（空格被消费，避免误触按钮）。
  bool handleKeyEvent(KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      resolver.spacePressed = event is KeyDownEvent;
      return true;
    }
    if (key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight) {
      ctrlPressed = event is KeyDownEvent;
      return false;
    }
    if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      shiftPressed = event is KeyDownEvent;
      return false;
    }
    if (key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight) {
      altPressed = event is KeyDownEvent;
      return false;
    }
    return false;
  }

  // ================= 单击 / 双击 / 长按合成 =================

  void _startLongPressTimer(PointerDownEvent event) {
    _longPressTimer?.cancel();
    _longPressTimer = Timer(const Duration(milliseconds: 450), () {
      if (_mode != InteractionMode.tool) {
        return;
      }
      // 指针仍停留在按下位置附近才触发长按。
      final current = _pointers[event.pointer];
      if (current != null && (current - event.position).distance < _tapSlop) {
        _longPressFired = true;
        canvas.handleEvent(CanvasLongPressEvent(
          screenPoint: event.localPosition,
          worldPoint: view.screenToWorld(event.localPosition),
          transform: view.transform,
          pointerCount: _pointers.length,
          timeStamp: event.timeStamp,
          shiftPressed: shiftPressed,
          ctrlPressed: ctrlPressed,
          altPressed: altPressed,
        ));
      }
    });
  }

  void _cancelLongPressTimer() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void _detectTap(PointerUpEvent event) {
    final downTime = _downTime;
    final moved = (event.localPosition - _downScreenPosition).distance;
    final duration =
        downTime == null ? Duration.zero : event.timeStamp - downTime;
    if (moved > _tapSlop ||
        duration > _tapMaxDuration ||
        _longPressFired ||
        event.buttons != 0) {
      return;
    }
    final lastTapTime = _lastTapTime;
    final lastTapPosition = _lastTapPosition;
    if (lastTapTime != null &&
        lastTapPosition != null &&
        event.timeStamp - lastTapTime < _doubleTapWindow &&
        (event.localPosition - lastTapPosition).distance <
            _doubleTapMaxDistance) {
      // 双击。
      _lastTapTime = null;
      _lastTapPosition = null;
      canvas.handleEvent(CanvasDoubleTapEvent(
        screenPoint: event.localPosition,
        worldPoint: view.screenToWorld(event.localPosition),
        transform: view.transform,
        pointerCount: _pointers.length,
        timeStamp: event.timeStamp,
        shiftPressed: shiftPressed,
        ctrlPressed: ctrlPressed,
        altPressed: altPressed,
      ));
    } else {
      _lastTapTime = event.timeStamp;
      _lastTapPosition = event.localPosition;
    }
  }

  // ================= 惯性滚动 =================

  void _startFlingIfFast() {
    if (_velocitySamples.isEmpty) {
      return;
    }
    final newestTime = _velocitySamples.last.$1;
    var totalDelta = Offset.zero;
    Duration? oldestTime;
    for (final (time, delta) in _velocitySamples.reversed) {
      if (newestTime - time > _velocityWindow) {
        break;
      }
      totalDelta += delta;
      oldestTime = time;
    }
    if (oldestTime == null) {
      return;
    }
    final span = newestTime - oldestTime;
    if (span <= Duration.zero) {
      return;
    }
    final velocity = totalDelta *
        (1e6 / span.inMicroseconds); // px/s
    if (velocity.distance > _flingMinVelocity) {
      view.startFling(velocity);
    }
  }

  /// 重置全部手势状态（如焦点丢失时调用）。
  void cancelAll() {
    _cancelLongPressTimer();
    _endToolGesture(commit: true);
    _mode = InteractionMode.idle;
    _pointers.clear();
    resolver.activePointers.clear();
    view.cancelFling();
  }
}
