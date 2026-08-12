import 'dart:ui';

import 'arrow_element.dart';
import 'canvas_element.dart';
import 'element_renderer.dart';
import 'ellipse_element.dart';
import 'image_element.dart';
import 'line_element.dart';
import 'path_element.dart';
import 'rect_element.dart';
import 'text_element.dart';

/// 元素渲染器 / 序列化工厂注册中心。
///
/// 每种元素类型对应一个渲染器（绘制与命中）与一个反序列化工厂。
/// 自定义元素类型通过 [register] 注册后即可被渲染与序列化。
class ElementRendererRegistry {
  ElementRendererRegistry._();

  static final Map<String, ElementRenderer<CanvasElement>> _renderers = {};
  static final Map<String, CanvasElement Function(Map<String, dynamic>)>
      _factories = {};
  static bool _builtinRegistered = false;

  /// 注册元素类型。
  static void register<T extends CanvasElement>(
    String type,
    ElementRenderer<T> renderer, {
    CanvasElement Function(Map<String, dynamic>)? fromJson,
  }) {
    _renderers[type] = renderer;
    if (fromJson != null) {
      _factories[type] = fromJson;
    }
  }

  /// 获取类型对应的渲染器；未注册返回 null（内置类型自动注册）。
  static ElementRenderer<CanvasElement>? getRenderer(String type) {
    ensureBuiltin();
    return _renderers[type];
  }

  /// 反序列化元素；类型未注册返回 null（内置类型自动注册）。
  static CanvasElement? fromJson(String type, Map<String, dynamic> json) {
    ensureBuiltin();
    return _factories[type]?.call(json);
  }

  /// 是否已注册过该类型。
  static bool hasType(String type) => _renderers.containsKey(type);

  /// 注册全部内置元素类型（幂等）。
  static void ensureBuiltin() {
    if (_builtinRegistered) {
      return;
    }
    _builtinRegistered = true;
    register('path', PathElementRenderer(), fromJson: PathElement.fromJson);
    register('line', LineElementRenderer(), fromJson: LineElement.fromJson);
    register('rect', RectElementRenderer(), fromJson: RectElement.fromJson);
    register(
        'ellipse', EllipseElementRenderer(), fromJson: EllipseElement.fromJson);
    register('arrow', ArrowElementRenderer(), fromJson: ArrowElement.fromJson);
    register('text', TextElementRenderer(), fromJson: TextElement.fromJson);
    register('image', ImageElementRenderer(), fromJson: ImageElement.fromJson);
  }
}

/// 顶层绘制入口：按元素类型分发到注册的渲染器，并应用元素透明度。
void paintElement(Canvas canvas, CanvasElement element) {
  if (!element.visible) {
    return;
  }
  final renderer = ElementRendererRegistry.getRenderer(element.type);
  if (renderer == null) {
    return;
  }
  if (element.opacity >= 1.0) {
    renderer.render(canvas, element);
  } else {
    canvas.saveLayer(
      null,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: element.opacity),
    );
    renderer.render(canvas, element);
    canvas.restore();
  }
}

/// 顶层命中测试入口：按元素类型分发到注册的渲染器。
bool hitTestRegisteredElement(
  CanvasElement element,
  Offset worldPoint,
  double tolerance,
) {
  final renderer = ElementRendererRegistry.getRenderer(element.type);
  if (renderer == null) {
    return element.hitTest(worldPoint, tolerance: tolerance);
  }
  return renderer.hitTest(element, worldPoint, tolerance);
}
