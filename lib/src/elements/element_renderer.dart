import 'dart:ui';

import 'canvas_element.dart';

/// 元素渲染器接口：每种元素类型对应一个渲染器，分离绘制逻辑与数据模型。
///
/// 渲染器在视图变换已应用的 Canvas 上绘制（世界坐标系）。
/// 自定义元素类型可通过 [ElementRendererRegistry] 注册渲染器。
abstract class ElementRenderer<T extends CanvasElement> {
  /// 绘制元素。
  void render(Canvas canvas, T element);

  /// 命中测试：默认委托给元素自身的 [CanvasElement.hitTest]，
  /// 自定义渲染器可覆写以提供更精确的命中逻辑。
  bool hitTest(T element, Offset worldPoint, double tolerance) =>
      element.hitTest(worldPoint, tolerance: tolerance);
}
