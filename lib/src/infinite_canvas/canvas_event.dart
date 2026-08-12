import 'dart:ui';

import 'package:flutter/services.dart';

import 'canvas_transform.dart';

/// 画布事件（sealed class）：手势层统一转换为工具可见的语义事件。
sealed class CanvasEvent {
  const CanvasEvent({
    required this.screenPoint,
    required this.worldPoint,
    required this.transform,
    this.pointerCount = 0,
    this.timeStamp = Duration.zero,
    this.shiftPressed = false,
    this.ctrlPressed = false,
    this.altPressed = false,
  });

  /// 指针在屏幕坐标系中的位置。
  final Offset screenPoint;

  /// 指针在世界坐标系中的位置。
  final Offset worldPoint;

  /// 事件发生时的视图变换快照。
  final CanvasTransform transform;

  /// 当前活跃指针数量。
  final int pointerCount;

  /// 事件时间戳。
  final Duration timeStamp;

  /// 修饰键状态（由手势层维护并填充）。
  final bool shiftPressed;
  final bool ctrlPressed;
  final bool altPressed;
}

/// 指针按下。
class CanvasPointerDownEvent extends CanvasEvent {
  const CanvasPointerDownEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
    this.pressure = 0.5,
    this.buttons = 0,
    this.kind = PointerDeviceKind.touch,
  });

  /// 压感 0.0 ~ 1.0（触控笔可用）。
  final double pressure;

  /// 按下的鼠标按键掩码。
  final int buttons;

  /// 指针设备类型。
  final PointerDeviceKind kind;
}

/// 指针移动。
class CanvasPointerMoveEvent extends CanvasEvent {
  const CanvasPointerMoveEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
    this.pressure = 0.5,
    this.delta = Offset.zero,
  });

  /// 压感 0.0 ~ 1.0。
  final double pressure;

  /// 相对上次事件的屏幕位移。
  final Offset delta;
}

/// 指针抬起。
class CanvasPointerUpEvent extends CanvasEvent {
  const CanvasPointerUpEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
    this.canceled = false,
  });

  /// 是否为中断（指针取消，如系统抢占）。
  final bool canceled;
}

/// 双击（手势层基于两次快速单击合成）。
class CanvasDoubleTapEvent extends CanvasEvent {
  const CanvasDoubleTapEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
  });
}

/// 长按（约 450ms 无移动触发）。
class CanvasLongPressEvent extends CanvasEvent {
  const CanvasLongPressEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
  });
}

/// 滚轮事件（Ctrl + 滚轮 → 缩放；裸滚轮 → 平移）。
class CanvasScrollEvent extends CanvasEvent {
  const CanvasScrollEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
    required this.scrollDelta,
  });

  /// 滚轮偏移（像素）。
  final Offset scrollDelta;
}

/// 键盘事件（分发给工具，如方向键微调）。
class CanvasKeyEvent extends CanvasEvent {
  const CanvasKeyEvent({
    required super.screenPoint,
    required super.worldPoint,
    required super.transform,
    super.pointerCount,
    super.timeStamp,
    super.shiftPressed,
    super.ctrlPressed,
    super.altPressed,
    required this.key,
    required this.isKeyDown,
  });

  /// 按键。
  final LogicalKeyboardKey key;

  /// 是否按下（false 表示抬起）。
  final bool isKeyDown;
}
