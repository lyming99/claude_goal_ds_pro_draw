import 'dart:ui';

import '../canvas/canvas_controller.dart';
import '../canvas/canvas_state.dart';
import '../elements/canvas_element.dart';
import '../elements/element_registry.dart';
import '../infinite_canvas/canvas_transform.dart';
import '../infinite_canvas/infinite_canvas_controller.dart';
import '../layers/canvas_layer.dart';

/// JSON 序列化 / 反序列化（SPEC 9.1 格式）。
///
/// ```json
/// {
///   "version": "1.0",
///   "canvas": { "backgroundColor": 4294967295,
///               "transform": { "scale": 1.0, "offset": { "dx": 0, "dy": 0 } } },
///   "layers": [ { "id": "...", "name": "图层 1", "visible": true,
///                 "locked": false, "opacity": 1.0, "elements": [ ... ] } ]
/// }
/// ```
class CanvasSerializer {
  CanvasSerializer._();

  static const String version = '1.0';

  /// 序列化（[transform] 为视图变换快照，缺省单位变换）。
  static Map<String, dynamic> toJson(
    CanvasController controller, {
    CanvasTransform? transform,
  }) {
    ElementRendererRegistry.ensureBuiltin();
    final state = controller.state;
    final t = transform ?? CanvasTransform.identity;
    return {
      'version': version,
      'canvas': {
        'backgroundColor': state.backgroundColor.toARGB32(),
        'transform': {
          'scale': t.scale,
          'offset': {'dx': t.offset.dx, 'dy': t.offset.dy},
        },
      },
      'layers': [
        for (final layer in state.layers)
          {
            ...layer.toJson(),
            'elements': [
              for (final element in state.elementsForLayer(layer.id))
                element.toJson(),
            ],
          },
      ],
    };
  }

  /// 反序列化：重建画布状态（清空历史）；[view] 提供时同步恢复视图变换。
  static void fromJson(
    Map<String, dynamic> json,
    CanvasController controller, {
    InfiniteCanvasController? view,
  }) {
    ElementRendererRegistry.ensureBuiltin();
    final canvasJson = (json['canvas'] as Map?)?.cast<String, dynamic>();
    final elements = <String, CanvasElement>{};
    final layers = <CanvasLayer>[];

    for (final layerJson in json['layers'] as List? ?? const []) {
      final map = (layerJson as Map).cast<String, dynamic>();
      final layer = CanvasLayer.fromJson(map);
      layers.add(layer);
      for (final elementJson in map['elements'] as List? ?? const []) {
        final elementMap = (elementJson as Map).cast<String, dynamic>();
        final type = elementMap['type'] as String?;
        if (type == null) {
          continue;
        }
        final element = ElementRendererRegistry.fromJson(type, elementMap);
        if (element == null) {
          continue;
        }
        // 归属以所在图层为准（防止数据不一致）。
        elements[element.id] = element.copyWith(layerId: layer.id);
      }
    }
    if (layers.isEmpty) {
      layers.add(CanvasState.defaultLayer());
    }

    final backgroundColor = Color(
      canvasJson?['backgroundColor'] as int? ?? 0xFFFFFFFF,
    );
    controller.loadDocument(CanvasState(
      elements: elements,
      layers: layers,
      backgroundColor: backgroundColor,
      revision: 0,
    ));

    if (view != null) {
      final t = (canvasJson?['transform'] as Map?)?.cast<String, dynamic>();
      if (t != null) {
        final offset = (t['offset'] as Map?)?.cast<String, dynamic>();
        view.setTransform(CanvasTransform(
          scale: (t['scale'] as num?)?.toDouble() ?? 1.0,
          offset: Offset(
            (offset?['dx'] as num?)?.toDouble() ?? 0,
            (offset?['dy'] as num?)?.toDouble() ?? 0,
          ),
        ));
      }
    }
  }
}
