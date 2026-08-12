# wenz_draw

跨平台高性能**无限画布绘图 SDK**（Android / iOS / Windows / Web），提供类 Excalidraw 风格的无限画布体验。

- 无限平移 / 缩放（手势、滚轮、触控板、惯性滚动）
- 多元素绘制：自由路径（压感）、直线、矩形、椭圆、箭头、文本、图片
- 完整选择系统：点选 / 框选 / 移动 / 8 向缩放 / 复制 / 置顶置底
- 图层管理：增删 / 可见性 / 锁定 / 透明度 / 排序 / 合并 + 离屏缓存
- 撤销重做（Command 模式 + 批量命令，100 步）
- 插件化工具系统与元素渲染器注册（自定义工具 / 元素类型）
- JSON 序列化、PNG / SVG 导出
- 性能：视口裁剪 + 四叉树空间索引（>200 元素）+ 图层 Picture 缓存 + RDP 路径简化 + LOD
- 最小依赖：仅 `uuid`（核心基于 Flutter SDK 原生能力）

## 快速开始

```dart
import 'package:wenz_draw/wenz_draw.dart';

final canvasController = CanvasController();
final viewController = InfiniteCanvasController(
  canvasController: canvasController,
);

Scaffold(
  body: InfiniteCanvasWidget(
    controller: viewController,
    config: const InfiniteCanvasConfig(
      showGrid: true,
      gridType: GridType.dots,
      backgroundColor: Colors.white,
      showMinimap: true,
      showZoomControls: true,
    ),
  ),
);
```

## 核心用法

### 工具与画笔

```dart
canvasController.setTool(PenTool.toolId);
canvasController.updateBrushSettings(
  const BrushSettings(color: Colors.black, width: 2.0, opacity: 1.0),
);
```

内置工具：`SelectTool` 选择、`PenTool` 画笔（压感 + RDP 简化）、`HighlighterTool` 荧光笔、
`LineTool` / `RectTool` / `EllipseTool` / `ArrowTool`（Shift 吸附）、`TextTool` 文本、
`EraserTool` 橡皮擦、`PanTool` 平移。

### 元素操作（全部可撤销）

```dart
canvasController.addElement(PathElement(
  id: UuidGenerator.generate(),
  layerId: canvasController.activeLayerId,
  points: const [PathPoint(position: Offset(0, 0)), PathPoint(position: Offset(50, 80))],
  style: const PaintStyle(color: Color(0xFF1E88E5), strokeWidth: 3),
));
canvasController.undo();  // Ctrl+Z
canvasController.redo();  // Ctrl+Y
canvasController.select('element-id');
canvasController.duplicateSelection();  // Ctrl+D
```

### 视图控制

```dart
viewController.pan(const Offset(100, 50));
viewController.zoomTo(2.0, focalPoint: const Offset(400, 300));
viewController.zoomIn();  // Ctrl+=
viewController.zoomOut(); // Ctrl+-
viewController.zoomToFit(canvasController.contentBounds!);
viewController.resetView();
```

### 图层

```dart
canvasController.addLayer(name: '标注层');
canvasController.toggleLayerVisibility(layerId);
canvasController.toggleLayerLock(layerId);
canvasController.setLayerOpacity(layerId, 0.5);
canvasController.reorderLayer(0, 1);
canvasController.mergeLayerDown(layerId);
```

### 序列化与导出

```dart
// JSON（含视图变换）
final json = CanvasSerializer.toJson(
  canvasController,
  transform: viewController.transform,
);
CanvasSerializer.fromJson(json, canvasController, view: viewController);

// PNG / SVG
final pngBytes = await PngExporter.export(canvasController.elements, pixelScale: 2);
final svg = SvgExporter.export(canvasController.elements);
```

## 手势与快捷键

| 操作 | 方式 |
|:---|:---|
| 平移 | 空格+拖拽 / 中键拖拽 / 滚轮 / PanTool / 双指 |
| 缩放 | Ctrl+滚轮 / 双指捏合 / 触控板捏合 / Ctrl+= / Ctrl+- |
| 惯性滚动 | 快速平移后松手（fling） |
| 框选 | 选择工具在空白处拖拽 |
| 右键 / 长按 | 上下文菜单（复制 / 层级 / 删除） |
| 快捷键 | Ctrl+Z/Y 撤销重做、Ctrl+A 全选、Ctrl+D 复制、Delete 删除、Esc 取消选择、方向键微调（Shift=10px） |
| 文本编辑 | 文本工具点击放置；选择工具双击文本编辑 |
| 缩放 | 选中后拖拽 8 向手柄（Shift+角手柄等比缩放） |

## 自定义扩展

SDK 的渲染器注册中心与工具管理器均为插件化设计：

```dart
// 1. 自定义元素（不可变 + copyWith + toJson）
class StarElement extends CanvasElement { ... }

// 2. 自定义渲染器
class StarElementRenderer extends ElementRenderer<StarElement> {
  @override
  void render(Canvas canvas, StarElement element) { ... }
}

// 3. 注册（渲染 + 序列化工厂）
ElementRendererRegistry.register('star', StarElementRenderer(), fromJson: StarElement.fromJson);

// 4. 自定义工具（拖拽成形状可继承 DragShapeTool）
class StarTool extends DragShapeTool { ... }
canvasController.toolManager.registerTool(StarTool());
```

完整示例见 `example/lib/star_tool.dart`。

## 架构

```
Widget 层    InfiniteCanvasWidget / Config / Minimap / ZoomControls
控制器层     InfiniteCanvasController（视图变换）→ CanvasController（元素/图层/选择/历史/工具）
工具层       ToolManager → CanvasTool（策略模式，sealed ToolResult）
渲染管线     背景网格 → 图层（Picture 缓存 + 视锥剔除 + 四叉树）→ 预览 → 选中装饰 → 叠加层
手势系统     Listener 原始指针 + GestureResolver 层次分发 + 惯性滚动
序列化层     JSON / PNG / SVG
```

- **坐标系统**：三层（Screen ↔ World ↔ Local），`CanvasTransform` 不可变仿射变换
- **元素模型**：不可变 + copyWith + 独立渲染器注册
- **历史记录**：Command 模式（Add/Remove/Move/Transform/StyleChange/Batch）
- **状态管理**：ChangeNotifier + 不可变 `CanvasState`（唯一数据源）

详细设计见 [`specs/wenz_draw_spec.md`](specs/wenz_draw_spec.md)。

## 示例应用

```bash
cd example
flutter run -d windows   # 或 chrome / android / ios
```

示例包含：完整工具栏（颜色 / 线宽）、图层面板、小地图、缩放控件、上下文菜单、
JSON/PNG 导出、图片插入，以及自定义星形元素/工具演示。

## 测试

```bash
flutter test          # 65 项单元 + Widget 测试
flutter analyze       # 零告警
```

覆盖：坐标变换、四叉树、RDP 路径简化、历史/图层/选择管理器、元素序列化往返、
控制器全流程、Widget 手势交互（平移/框选/双击编辑/快捷键）。

## 目录结构

```
lib/
├── wenz_draw.dart                      # 公共 API 导出
├── src/
│   ├── infinite_canvas/                # Widget / 视图控制器 / 配置 / 绘制器 / 变换 / 事件 / 小地图 / 缩放控件
│   ├── canvas/                         # 核心控制器 / 状态 / 元素管理 / 选择 / 样式 / 空间索引
│   ├── elements/                       # 7 类内置元素 + 渲染器接口 + 注册中心
│   ├── tools/                          # 10 个内置工具 + ToolManager + 画笔配置
│   ├── history/                        # Command 模式 + 6 类命令 + 历史管理器
│   ├── layers/                         # 图层模型（离屏缓存）+ 图层管理器
│   ├── rendering/                      # 网格 / 选中装饰 / 视锥剔除
│   ├── gestures/                       # 手势仲裁 / 统一处理器 / 惯性滚动
│   ├── serialization/                  # JSON 序列化 + PNG/SVG 导出
│   └── utils/                          # 四叉树 / RDP / 数学工具 / UUID
example/                                # 示例应用（含自定义星形工具演示）
```

## 技术基线

- Flutter SDK >= 3.3.0 | Dart SDK ^3.8.0
- 依赖：`uuid ^4.0.0`（唯一外部依赖）
