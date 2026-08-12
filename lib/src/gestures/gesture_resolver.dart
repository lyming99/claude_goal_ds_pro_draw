import 'package:flutter/gestures.dart';

/// 手势类型（优先级从高到低）。
enum GestureType {
  /// 滚轮（Ctrl → 焦点缩放；裸滚轮 → 平移）。
  wheelZoom,

  /// 双指捏合缩放 + 平移。
  pinchZoomPan,

  /// 空格 + 拖拽临时平移。
  temporaryPan,

  /// 交给当前工具处理。
  tool,
}

/// 手势冲突解决器：按层次分发（SPEC 六、手势系统）。
///
/// 层级：
/// 1. 滚轮事件 → 缩放/平移
/// 2. 双指 → 捏合缩放+平移（始终优先于工具）
/// 3. 空格按住 → 临时平移
/// 4. 其余单指 → 当前工具（工具不消费时回退平移）
class GestureResolver {
  /// 空格是否按住。
  bool spacePressed = false;

  /// 当前活跃指针集合。
  final Set<int> activePointers = {};

  /// 解析事件 → 手势类型。
  GestureType resolve(PointerEvent event) {
    if (event is PointerScrollEvent) {
      return GestureType.wheelZoom;
    }
    if (activePointers.length >= 2) {
      return GestureType.pinchZoomPan;
    }
    if (spacePressed) {
      return GestureType.temporaryPan;
    }
    return GestureType.tool;
  }
}
