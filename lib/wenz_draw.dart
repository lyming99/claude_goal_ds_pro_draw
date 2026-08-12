/// wenz_draw — 跨平台高性能无限画布绘图 SDK。
///
/// 类 Excalidraw 风格的无限画布：无限平移/缩放、多元素绘制、
/// 图层管理、撤销重做与插件化工具系统。
///
/// 快速开始：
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
library;


// === 核心 Widget ===
export 'src/infinite_canvas/infinite_canvas_widget.dart';
export 'src/infinite_canvas/infinite_canvas_config.dart';
export 'src/infinite_canvas/minimap_widget.dart';
export 'src/infinite_canvas/zoom_controls_widget.dart';

// === 控制器 ===
export 'src/infinite_canvas/infinite_canvas_controller.dart';
export 'src/canvas/canvas_controller.dart';
export 'src/canvas/canvas_state.dart';

// === 变换 ===
export 'src/infinite_canvas/canvas_transform.dart';

// === 元素 ===
export 'src/elements/canvas_element.dart';
export 'src/elements/path_element.dart';
export 'src/elements/line_element.dart';
export 'src/elements/rect_element.dart';
export 'src/elements/ellipse_element.dart';
export 'src/elements/arrow_element.dart';
export 'src/elements/text_element.dart';
export 'src/elements/image_element.dart';
export 'src/elements/element_renderer.dart';
export 'src/elements/element_registry.dart';

// === 工具 ===
export 'src/tools/canvas_tool.dart';
export 'src/tools/tool_manager.dart';
export 'src/tools/brush_settings.dart';
export 'src/tools/select_tool.dart';
export 'src/tools/pen_tool.dart';
export 'src/tools/highlighter_tool.dart';
export 'src/tools/line_tool.dart';
export 'src/tools/rect_tool.dart';
export 'src/tools/ellipse_tool.dart';
export 'src/tools/arrow_tool.dart';
export 'src/tools/text_tool.dart';
export 'src/tools/eraser_tool.dart';
export 'src/tools/pan_tool.dart';

// === 图层 ===
export 'src/layers/canvas_layer.dart';
export 'src/layers/layer_manager.dart';

// === 历史 ===
export 'src/history/canvas_command.dart';
export 'src/history/history_manager.dart';
export 'src/history/commands/add_element_command.dart';
export 'src/history/commands/remove_element_command.dart';
export 'src/history/commands/move_element_command.dart';
export 'src/history/commands/transform_command.dart';
export 'src/history/commands/style_change_command.dart';
export 'src/history/commands/batch_command.dart';

// === 选择 ===
export 'src/canvas/selection_manager.dart';
export 'src/canvas/spatial_index.dart';

// === 样式 ===
export 'src/canvas/paint_style.dart';

// === 事件 ===
export 'src/infinite_canvas/canvas_event.dart';

// === 渲染 ===
export 'src/rendering/grid_renderer.dart';
export 'src/rendering/selection_renderer.dart';
export 'src/rendering/viewport_culling.dart';

// === 序列化 ===
export 'src/serialization/canvas_serializer.dart';
export 'src/serialization/exporters/png_exporter.dart';
export 'src/serialization/exporters/svg_exporter.dart';

// === 工具函数 ===
export 'src/utils/quad_tree.dart';
export 'src/utils/path_simplifier.dart';
export 'src/utils/math_utils.dart';
export 'src/utils/uuid_generator.dart';

// === 平台兼容桩 ===
export 'wenz_draw_platform_interface.dart';
