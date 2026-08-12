# wenz_draw 无限画布 SDK 开发规格书 (SPEC)

> 来源：`flutter无限画布.md` 三方案整合方案。本文为可执行规格：保留原方案的架构与接口设计，并补充实施决策与偏差记录。
> 状态：实施中（对应 Phase 1~6 全部落地，见文末检查清单）

---

## 一、方案定位与目标

**项目定位：跨平台 Flutter 高性能无限画布绘图 SDK（Android / iOS / Windows / Web）**

**核心目标：**

- 提供类 Excalidraw 风格的无限画布体验
- 支持无限平移/缩放、多元素绘制、图层管理、撤销重做
- 插件化工具系统，可扩展自定义绘制工具
- 保持最小依赖原则，核心基于 Flutter SDK 原生能力

**技术基线：**

- Flutter SDK >= 3.3.0 | Dart SDK ^3.8.0
- 渲染方案：CustomPainter + Canvas 2D（不依赖第三方画布库）
- 状态管理：ChangeNotifier（作为底层库保持最小依赖）

## 二、三方案对比与取舍

| 维度 | 方案1（架构型） | 方案2（Excalidraw型） | 方案3（工程型） | **综合方案取舍** |
|:---|:---|:---|:---|:---|
| 坐标系统 | 二层（Screen↔Canvas） | 三层（Screen↔Canvas↔World） | 二层（Screen↔World） | **三层坐标系，概念更清晰** |
| 元素模型 | 不可变 + copyWith + 独立渲染器注册 | 简单抽象 + draw() 方法 | 抽象基类 + 含变换矩阵 | **不可变元素 + 独立渲染器注册，扩展性最优** |
| 历史记录 | Command 模式（精细） | 快照模式（简单） | Command 模式（含批量命令） | **Command 模式 + BatchCommand，兼顾精细和批量** |
| 工具系统 | 策略模式 + ToolResult sealed class | DrawTool 枚举 + 简单接口 | 策略模式 + PointerEvent 回调 | **策略模式 + sealed ToolResult + PointerEvent，最灵活** |
| 图层系统 | LayerManager + zIndex | 无独立图层 | LayerManager + 离屏缓存 | **完整图层系统 + 离屏缓存** |
| 空间索引 | 未提及 | 可选（R-Tree） | 四叉树（推荐） | **四叉树，动态元素场景表现好** |
| 手势系统 | 优先级分层 + 手势竞技场 | 状态机 + 模式矩阵 | 层次分发 + GestureResolver | **层次分发 + GestureResolver + 状态机** |
| 性能优化 | 7 项策略（视口裁剪、图层缓存等） | 7 项策略（含 LOD、空间索引） | 5 项策略（含帧率控制） | **全部采纳，按优先级分阶段实施** |
| 已有代码兼容 | 未考虑 | 未考虑 | 考虑了已有代码问题 | **修正已知 Bug，兼容已有接口** |

## 三、整体架构设计

### 3.1 分层架构

```
┌─────────────────────────────────────────────────────────┐
│                   Widget Layer (API)                     │
│    InfiniteCanvasWidget / InfiniteCanvasConfig           │
├─────────────────────────────────────────────────────────┤
│                 Controller Layer                         │
│  ┌────────────────────────────────────────────────────┐ │
│  │           InfiniteCanvasController                 │ │
│  │    (视图变换: pan/zoom/rotate + 坐标转换)          │ │
│  └──────────────────────┬─────────────────────────────┘ │
│                         │ 委托                           │
│  ┌──────────────────────▼─────────────────────────────┐ │
│  │             CanvasController                        │ │
│  │    (核心画布逻辑: 元素/图层/选择/历史/工具协调)     │ │
│  ├──────────┬──────────┬──────────┬───────────────────┤ │
│  │ Element  │  Layer   │ Selection│   History         │ │
│  │ Manager  │  Manager │  Manager │   Manager         │ │
│  └──────────┴──────────┴──────────┴───────────────────┘ │
├─────────────────────────────────────────────────────────┤
│                  Tool Layer                              │
│    ToolManager → CanvasTool (策略模式)                    │
│    PenTool / LineTool / RectTool / EllipseTool / ...    │
├─────────────────────────────────────────────────────────┤
│                Rendering Pipeline                        │
│  ┌──────────┬──────────┬──────────┬───────────────────┐ │
│  │ Spatial  │ Viewport │ Element  │  Background       │ │
│  │ Index    │ Culling  │ Renderer │  Painter          │ │
│  │ (QuadTree)│         │ Registry │  (Grid/Dots)      │ │
│  └──────────┴──────────┴──────────┴───────────────────┘ │
├─────────────────────────────────────────────────────────┤
│                 Gesture System                           │
│  ┌──────────┬──────────┬──────────┬───────────────────┐ │
│  │ Gesture  │ Pan/Zoom │ Tool     │  Keyboard         │ │
│  │ Resolver │ Handler  │ Dispatch │  Shortcuts        │ │
│  └──────────┴──────────┴──────────┴───────────────────┘ │
├─────────────────────────────────────────────────────────┤
│              Serialization Layer                         │
│    JsonSerializer / PngExporter / SvgExporter            │
└─────────────────────────────────────────────────────────┘
```

### 3.2 设计原则

| 原则 | 说明 |
|:---|:---|
| **不可变数据** | 所有元素（CanvasElement）为不可变对象，通过 copyWith 修改 |
| **单一数据源** | CanvasState 作为唯一状态源，通过 Controller 驱动变更 |
| **单向数据流** | 手势 → Controller → State → Render，禁止反向依赖 |
| **策略模式工具** | Tool 采用策略模式，可扩展自定义绘制工具 |
| **命令模式历史** | 所有修改操作封装为 Command，支持精确撤销/重做 |
| **增量渲染** | 仅重绘视口内可见元素（视口裁剪 + 四叉树空间索引） |
| **最小依赖** | 核心功能基于 Flutter SDK，仅 uuid 作为必要外部依赖 |

## 四、坐标系统

### 4.1 三层坐标系

```
屏幕坐标 (Screen)  ← 手势输入、UI 叠加层
    │  screenPoint = worldPoint * scale + offset
    │  worldPoint  = (screenPoint - offset) / scale
    ▼
世界坐标 (World)   ← 元素存储、数据序列化、命中测试
    │  (元素局部变换矩阵)
    ▼
局部坐标 (Local)   ← 元素内部绘制（旋转/缩放后的坐标系）
```

### 4.2 CanvasTransform（不可变 2D 仿射变换：平移 + 缩放）

```dart
class CanvasTransform {
  final double scale;     // 缩放比例，默认 1.0，范围 0.1 ~ 10.0
  final Offset offset;    // 画布原点在屏幕上的位置
  const CanvasTransform({this.scale = 1.0, this.offset = Offset.zero});
  static const identity = CanvasTransform();
  Offset screenToWorld(Offset screenPoint) => (screenPoint - offset) / scale;
  Offset worldToScreen(Offset worldPoint) => worldPoint * scale + offset;
  Rect visibleWorldRect(Size viewportSize) => Rect.fromLTWH(
    -offset.dx / scale, -offset.dy / scale,
    viewportSize.width / scale, viewportSize.height / scale);
  CanvasTransform pan(Offset delta) => copyWith(offset: offset + delta);
  CanvasTransform zoomTo(double newScale, Offset focalPoint); // 焦点不变缩放
  CanvasTransform reset() => const CanvasTransform();
  Matrix4 toMatrix4();
}
```

### 4.3 以焦点为中心的缩放算法

```dart
CanvasTransform zoomTo(double newScale, Offset focalPoint) {
  newScale = newScale.clamp(0.1, 10.0);
  final worldPoint = screenToWorld(focalPoint);   // 缩放前焦点对应世界坐标
  final newOffset = Offset(
    focalPoint.dx - worldPoint.dx * newScale,     // 缩放后该世界点仍在屏幕原位
    focalPoint.dy - worldPoint.dy * newScale);
  return CanvasTransform(scale: newScale, offset: newOffset);
}
```

## 五、核心模块详细设计

### 5.1 元素系统 (elements/)

#### 5.1.1 元素基类（不可变）

```dart
abstract class CanvasElement {
  String get id;        // UUID
  String get type;      // 元素类型标识
  String get layerId;   // 所属图层 ID
  Rect get bounds;      // 世界坐标系下的包围盒
  bool get visible;
  double get opacity;   // 0.0~1.0
  int get zIndex;       // 层级排序
  bool hitTest(Offset worldPoint, {double tolerance = 5.0});
  Map<String, dynamic> toJson();
  CanvasElement copyWith({...});
  CanvasElement translate(Offset delta);
  CanvasElement scaleElement(double factor, {Offset? pivot});
}
```

#### 5.1.2 内置元素类型

| 类型 | 类名 | 核心属性 |
|:---|:---|:---|
| 自由路径 | PathElement | List<PathPoint> points, PaintStyle style |
| 直线 | LineElement | Offset start, end, PaintStyle style |
| 矩形 | RectElement | Rect rect, double borderRadius, PaintStyle stroke, PaintStyle? fill |
| 椭圆 | EllipseElement | Rect rect, PaintStyle stroke, PaintStyle? fill |
| 箭头 | ArrowElement | Offset start, end, ArrowHeadStyle headStyle, PaintStyle style |
| 文本 | TextElement | Offset position, String text, TextStyle style |
| 图片 | ImageElement | Rect rect, ImageProvider image, BoxFit fit |

#### 5.1.3 PathPoint（支持压感）

```dart
class PathPoint {
  final Offset position;   // 世界坐标
  final double pressure;   // 压感 0.0~1.0
  final double timestamp;  // 时间戳（毫秒）
  const PathPoint({required this.position, this.pressure = 0.5, this.timestamp = 0});
}
```

#### 5.1.4 元素渲染器注册

```dart
abstract class ElementRenderer<T extends CanvasElement> {
  void render(Canvas canvas, T element);
  bool hitTest(T element, Offset worldPoint, double tolerance);
}
class ElementRendererRegistry {
  static void register<T extends CanvasElement>(String type, ElementRenderer<T> renderer);
  static ElementRenderer? getRenderer(String type);
}
```

### 5.2 工具系统 (tools/)

#### 5.2.1 工具接口（策略模式）与 ToolResult（sealed class）

```dart
abstract class CanvasTool {
  String get id;
  String get name;
  IconData get icon;
  void onActivate(CanvasController controller) {}
  void onDeactivate(CanvasController controller) {}
  ToolResult handleEvent(CanvasEvent event, CanvasController controller);
  void paintPreview(Canvas canvas, Size size, CanvasTransform transform) {}
}
sealed class ToolResult {}
class ToolResultNone extends ToolResult {}          // 无操作
class ToolResultElement extends ToolResult { final CanvasElement element; }
class ToolResultPreview extends ToolResult { final CanvasElement preview; }
class ToolResultConsumed extends ToolResult {}      // 事件已消费
class ToolResultSelect extends ToolResult { final Set<String> selectedIds; }
```

#### 5.2.2 画布事件（sealed class）

```dart
sealed class CanvasEvent {
  final Offset screenPoint;
  final Offset worldPoint;
  final CanvasTransform transform;
  final int pointerCount;
}
class CanvasPointerDownEvent extends CanvasEvent { ... }
class CanvasPointerMoveEvent extends CanvasEvent { ... }
class CanvasPointerUpEvent extends CanvasEvent { ... }
class CanvasDoubleTapEvent extends CanvasEvent { ... }
class CanvasLongPressEvent extends CanvasEvent { ... }
class CanvasScrollEvent extends CanvasEvent { final Offset scrollDelta; }
class CanvasKeyEvent extends CanvasEvent { final LogicalKeyboardKey key; final bool isKeyDown; }
```

#### 5.2.3 内置工具

| 工具 | 类名 | 说明 |
|:---|:---|:---|
| 选择 | SelectTool | 点选/框选/移动/缩放元素 |
| 画笔 | PenTool | 自由绘制路径（支持压感） |
| 直线 | LineTool | 拖拽绘制直线 |
| 矩形 | RectTool | 拖拽绘制矩形 |
| 椭圆 | EllipseTool | 拖拽绘制椭圆 |
| 箭头 | ArrowTool | 拖拽绘制箭头 |
| 文本 | TextTool | 点击输入文本 |
| 橡皮擦 | EraserTool | 擦除经过的元素 |
| 荧光笔 | HighlighterTool | 半透明宽笔触 |
| 平移 | PanTool | 专用平移模式 |

#### 5.2.4 ToolManager

```dart
class ToolManager extends ChangeNotifier {
  void registerTool(CanvasTool tool);
  void setActiveTool(String toolId);
  CanvasTool? get activeTool;
  List<CanvasTool> get tools;
  ToolResult dispatch(CanvasEvent event, CanvasController controller);
  BrushSettings get brushSettings;
  void updateBrushSettings(BrushSettings settings);
}
```

### 5.3 历史记录系统 (history/)

#### 5.3.1 Command 模式

```dart
abstract class CanvasCommand {
  CanvasState execute(CanvasState state);
  CanvasState undo(CanvasState state);
  String get description;
}
// 具体命令：AddElementCommand / RemoveElementCommand / MoveElementCommand /
//          TransformCommand / StyleChangeCommand / BatchCommand（批量）
```

#### 5.3.2 HistoryManager

```dart
class HistoryManager {
  final int maxHistory = 100;
  CanvasState execute(CanvasCommand command, CanvasState state);
  CanvasState undo(CanvasState state);
  CanvasState redo(CanvasState state);
  bool get canUndo;  bool get canRedo;  void clear();
}
```

### 5.4 图层系统 (layers/)

```dart
class CanvasLayer {
  final String id;  final String name;
  final bool isVisible;  final bool isLocked;
  final double opacity;       // 0.0 ~ 1.0
  final BlendMode blendMode;
  CanvasLayer copyWith({...});
  // 离屏缓存（性能优化用）: ui.Picture? _cachedPicture; bool _isDirty;
  void markDirty();
}
class LayerManager extends ChangeNotifier {
  void addLayer({String? name});   void removeLayer(String id);
  void setActiveLayer(String id);
  void toggleVisibility(String id);  void toggleLock(String id);
  void setOpacity(String id, double opacity);
  void reorder(int oldIndex, int newIndex);   void mergeDown(String id);
  List<CanvasLayer> get layers;  CanvasLayer? get activeLayer;
  List<CanvasLayer> get visibleLayers;
}
```

### 5.5 选择系统 (selection/)

```dart
class SelectionManager extends ChangeNotifier {
  void select(String id, {bool addToSelection = false});
  void selectInRect(Rect worldRect, List<CanvasElement> elements);
  void selectAll(List<CanvasElement> elements);
  void deselectAll();   void removeFromSelection(String id);
  Set<String> get selectedIds;   bool isSelected(String id);
  List<CanvasElement> getSelectedElements(List<CanvasElement> all);
}
```

### 5.6 CanvasController（核心画布控制器）

```dart
class CanvasController extends ChangeNotifier {
  // 元素 CRUD（进撤销栈）
  void addElement(CanvasElement element);
  void removeElement(String id);
  void removeElements(Iterable<String> ids);
  void updateElement(String id, CanvasElement element);
  List<CanvasElement> get elements;
  // 选择
  void select(String? id, {bool addToSelection = false});
  void selectInRect(Rect worldRect);   void selectAll();
  void deselectAll();   List<CanvasElement> get selectedElements;
  // 撤销/重做
  void undo();  void redo();  bool get canUndo;  bool get canRedo;
  // 工具
  void setTool(String toolId);   CanvasTool? get currentTool;
  // 序列化
  Map<String, dynamic> toJson();  void fromJson(Map<String, dynamic> json);
}
```

### 5.7 InfiniteCanvasController（视图变换控制器）

```dart
class InfiniteCanvasController extends ChangeNotifier {
  final CanvasController canvasController;
  static const minScale = 0.1;  static const maxScale = 10.0;
  void pan(Offset delta);
  void zoomTo(double newScale, {Offset? focalPoint});
  void zoomIn();   void zoomOut();
  void resetView();   void zoomToFit(Rect contentBounds);
  Offset screenToWorld(Offset screenPoint);  Offset worldToScreen(Offset worldPoint);
  Rect get visibleWorldRect;
  void startFling(Offset velocity);  void cancelFling();
}
```

## 六、手势系统

### 6.1 手势层次分发

```
Level 0: 系统手势（返回等）— Flutter 自动处理
Level 1: 画布级手势（始终优先响应）
  ├── 双指缩放/平移 (Pinch)
  ├── Ctrl + 鼠标滚轮缩放（普通滚轮 → 平移）
  └── 空格 + 拖拽 → 临时平移
Level 2: 工具级手势
  └── 当前活跃工具的指针事件
Level 3: 回退
  └── 单指拖拽（无工具消费时）→ 画布平移
```

### 6.2 GestureResolver

```dart
class GestureResolver {
  bool _isSpacePressed = false;
  Set<int> _activePointers = {};
  GestureType resolve(PointerEvent event) {
    if (event is PointerScrollEvent) return GestureType.wheelZoom;   // Ctrl 缩放 / 裸滚轮平移
    if (_activePointers.length >= 2) return GestureType.pinchZoomPan;
    if (_isSpacePressed) return GestureType.temporaryPan;
    return GestureType.tool;
  }
}
enum GestureType { wheelZoom, pinchZoomPan, temporaryPan, tool }
```

### 6.3 手势状态机

```
               ┌──────────┐
  ┌───────────►│   IDLE   │◄────────────┐
  │            └────┬─────┘             │
  │  1 finger    2 fingers   longPress  │
  │  (tool)      (canvas)     (context) │
  │   ▼            ▼            ▼       │
  │ TOOLING     ZOOMING/     CONTEXT    │
  │             PANNING                 │
  └──────────── 手势结束 / 手指抬起 ─────┘
```

## 七、渲染管线

### 7.1 分层渲染（从底到顶）

```
Layer 1: BackgroundLayer  → 背景色 + 无限网格/点阵
Layer 2: ElementLayer     → 已确认的绘图元素（视锥剔除 + 四叉树查询）
Layer 3: PreviewLayer     → 正在绘制的预览元素
Layer 4: SelectionLayer   → 选中框 + 变换控制手柄
Layer 5: OverlayLayer     → 小地图、缩放指示器等 UI 叠加（不参与变换）
```

### 7.2 核心 Paint 方法（要点）

```dart
void paint(Canvas canvas, Size size) {
  canvas.drawColor(backgroundColor, BlendMode.srcOver);       // 1. 背景
  _drawGrid(canvas, size);                                    // 2. 自适应网格
  canvas.save();
  canvas.translate(transform.offset.dx, transform.offset.dy); // 3. 视图变换
  canvas.scale(transform.scale);
  for (final layer in visibleLayers) {                        // 4. 可见图层
    if (!layer.isDirty && layer.cachedPicture != null) { drawPicture; continue; } // 缓存
    final visible = spatialIndex.query(visibleWorldRect);     // 视锥剔除 + 四叉树
    for (final element in visible.sorted(by zIndex)) {
      ElementRendererRegistry.getRenderer(element.type)?.render(canvas, element);
    }
  }
  currentTool?.paintPreview(canvas, size, transform);         // 5. 工具预览
  canvas.restore();
  _drawSelectionDecorations(canvas);                          // 6. 选中装饰（屏幕空间）
  _drawOverlayIndicators(canvas, size);                       // 7. UI 叠加
}
```

### 7.3 自适应网格

```dart
double _getGridSize(double scale) {
  const base = 50.0;
  if (scale < 0.25) return base * 8;
  if (scale < 0.5)  return base * 4;
  if (scale < 1.0)  return base * 2;
  if (scale < 2.0)  return base;
  if (scale < 4.0)  return base / 2;
  return base / 4;
}
```

## 八、性能优化策略

| 策略 | 说明 | 优先级 | 阶段 |
|:---|:---|:---|:---|
| 视口裁剪 | 只绘制 visibleWorldRect 内的元素 | 🔴 必须 | Phase 1 |
| 脏标记重绘 | shouldRepaint 仅在状态变化时返回 true | 🔴 必须 | Phase 1 |
| 四叉树空间索引 | 元素 >200 时引入，加速视锥查询 O(log n) | 🔴 必须 | Phase 4 |
| 图层离屏缓存 | 不可变图层用 PictureRecorder 缓存为 Picture | 🟡 推荐 | Phase 3 |
| 路径简化 | RDP 算法实时简化，1000 点 → 100-200 点 | 🟡 推荐 | Phase 2 |
| 指针事件节流 | 高速绘制时 throttle 到 ~8ms | 🟡 推荐 | Phase 4 |
| LOD 分级 | 极小缩放时简化渲染 | 🟢 可选 | Phase 5 |
| 延迟提交 | 拖拽中只更新 previewElement，松手后提交 | 🔴 必须 | Phase 2 |
| 异步图片解码 | instantiateImageCodec 不阻塞主线程 | 🟢 可选 | Phase 5 |
| 分帧渲染 | 大量元素分批绘制避免掉帧 | 🟢 可选 | Phase 5 |

## 九、序列化与持久化

### 9.1 JSON 数据格式

```json
{
  "version": "1.0",
  "canvas": { "backgroundColor": "#FFFFFF",
              "transform": { "scale": 1.0, "offset": { "dx": 0, "dy": 0 } } },
  "layers": [
    { "id": "layer_1", "name": "图层 1", "visible": true, "locked": false,
      "opacity": 1.0,
      "elements": [
        { "id": "elem_1", "type": "path",
          "points": [{"x":100,"y":200,"pressure":0.5}],
          "style": {"color":"#000000","strokeWidth":2.0} } ] } ]
}
```

### 9.2 导出能力

| 格式 | 说明 | 阶段 |
|:---|:---|:---|
| JSON | 画布数据序列化/反序列化 | Phase 5 |
| PNG | 导出为图片 | Phase 6 |
| SVG | 导出为矢量图 | Phase 6 |

## 十、文件目录结构

```
lib/
├── wenz_draw.dart                          # 库入口，导出公共 API
├── wenz_draw_method_channel.dart           # 平台通道（最小兼容桩）
├── wenz_draw_platform_interface.dart       # 平台接口（最小兼容桩）
├── wenz_draw_web.dart                      # Web 平台（最小兼容桩）
├── src/
│   ├── infinite_canvas/
│   │   ├── infinite_canvas_widget.dart     # InfiniteCanvasWidget (StatefulWidget)
│   │   ├── infinite_canvas_controller.dart # 视图变换控制器
│   │   ├── infinite_canvas_config.dart     # 配置项（网格类型、背景色等）
│   │   ├── infinite_canvas_painter.dart    # CustomPainter 主渲染器
│   │   ├── canvas_transform.dart           # 不可变变换数据结构
│   │   ├── canvas_event.dart               # 事件定义 (sealed class)
│   │   ├── minimap_widget.dart             # 小地图 Widget
│   │   └── zoom_controls_widget.dart       # 缩放控制面板（P5-5，新增文件）
│   ├── canvas/
│   │   ├── canvas_controller.dart          # 核心画布控制器
│   │   ├── canvas_state.dart               # 画布全局状态（不可变）
│   │   ├── element_manager.dart            # 元素 CRUD 管理
│   │   ├── selection_manager.dart          # 选择管理器
│   │   ├── paint_style.dart                # 画笔样式模型
│   │   └── spatial_index.dart              # 四叉树空间索引门面
│   ├── elements/
│   │   ├── canvas_element.dart             # 元素抽象基类
│   │   ├── path_element.dart               # 自由路径 (+PathPoint)
│   │   ├── line_element.dart               # 直线
│   │   ├── rect_element.dart               # 矩形
│   │   ├── ellipse_element.dart            # 椭圆
│   │   ├── arrow_element.dart              # 箭头
│   │   ├── text_element.dart               # 文本
│   │   ├── image_element.dart              # 图片
│   │   ├── element_renderer.dart           # 渲染器接口
│   │   └── element_registry.dart           # 渲染器/工厂注册中心
│   ├── tools/
│   │   ├── canvas_tool.dart                # 工具接口 & ToolResult
│   │   ├── tool_manager.dart               # 工具管理器
│   │   ├── brush_settings.dart             # 画笔配置
│   │   ├── select_tool.dart / pen_tool.dart / highlighter_tool.dart
│   │   ├── line_tool.dart / rect_tool.dart / ellipse_tool.dart / arrow_tool.dart
│   │   ├── text_tool.dart / eraser_tool.dart / pan_tool.dart
│   ├── history/
│   │   ├── canvas_command.dart             # 命令接口
│   │   ├── history_manager.dart            # 历史管理器
│   │   └── commands/
│   │       ├── add_element_command.dart / remove_element_command.dart
│   │       ├── move_element_command.dart / transform_command.dart
│   │       ├── style_change_command.dart / batch_command.dart
│   ├── layers/
│   │   ├── canvas_layer.dart               # 图层模型
│   │   └── layer_manager.dart              # 图层管理器
│   ├── rendering/
│   │   ├── grid_renderer.dart              # 网格渲染（自适应密度）
│   │   ├── selection_renderer.dart         # 选中框 + 控制手柄
│   │   └── viewport_culling.dart           # 视锥剔除
│   ├── gestures/
│   │   ├── gesture_resolver.dart           # 手势冲突解决
│   │   ├── canvas_gesture_handler.dart     # 统一手势处理
│   │   └── inertia_scroll.dart             # 惯性滚动
│   ├── serialization/
│   │   ├── canvas_serializer.dart          # JSON 序列化/反序列化
│   │   └── exporters/
│   │       ├── png_exporter.dart           # PNG 导出
│   │       └── svg_exporter.dart           # SVG 导出
│   └── utils/
│       ├── path_simplifier.dart            # RDP 路径简化算法
│       ├── quad_tree.dart                  # 四叉树数据结构
│       ├── math_utils.dart                 # 数学工具函数
│       └── uuid_generator.dart             # UUID 生成
example/
└── lib/
    └── main.dart                           # 示例 App
```

## 十一、公共 API 设计

`lib/wenz_draw.dart` 统一导出：核心 Widget（InfiniteCanvasWidget/Config）、控制器（InfiniteCanvasController/CanvasController）、变换（CanvasTransform）、全部元素、工具与 ToolManager/BrushSettings、图层（CanvasLayer/LayerManager）、历史（CanvasCommand/HistoryManager）、样式（PaintStyle）、事件（CanvasEvent）、选择（SelectionManager）、渲染器（ElementRenderer/ElementRendererRegistry）。

## 十二、使用示例

```dart
final canvasController = CanvasController();
final viewController = InfiniteCanvasController(canvasController: canvasController);

Scaffold(
  body: InfiniteCanvasWidget(
    controller: viewController,
    config: const InfiniteCanvasConfig(
      showGrid: true, gridType: GridType.dots,
      backgroundColor: Colors.white,
    ),
  ),
);

canvasController.setTool(PenTool.id);
canvasController.updateBrushSettings(const BrushSettings(color: Colors.black, width: 2.0));
canvasController.addElement(PathElement(...));
canvasController.undo();
viewController.zoomIn();  viewController.resetView();
canvasController.select('element-id');
```

## 十三、分阶段开发计划

### Phase 1：核心骨架 — 可无限平移缩放的空白画布
P1-1 CanvasTransform / P1-2 CanvasState / P1-3 InfiniteCanvasController / P1-4 InfiniteCanvasPainter / P1-5 GridRenderer / P1-6 InfiniteCanvasWidget / P1-7 GestureResolver + 基础手势 / P1-8 公共导出 / P1-9 uuid 依赖
**验收：自由平移缩放，网格自适应密度，惯性滚动流畅**

### Phase 2：绘图能力 — 可绘制基础图形
P2-1 CanvasElement 基类 / P2-2 Renderer 接口 + 注册中心 / P2-3~6 Path/Line/Rect/Ellipse 元素+渲染器 / P2-7 CanvasTool + ToolResult / P2-8 ToolManager / P2-9 PenTool（含 RDP 简化）/ P2-10 Line/Rect/Ellipse 工具 / P2-11 CanvasController / P2-12 绘制预览 / P2-13 视口裁剪
**验收：可绘制自由路径、直线、矩形、椭圆，拖拽实时预览**

### Phase 3：交互增强 — 完整的选择和编辑
P3-1 SelectionManager / P3-2 SelectTool（点选+框选+移动）/ P3-3 选中框+变换手柄 / P3-4 ArrowElement+ArrowTool / P3-5 TextElement+TextTool / P3-6 EraserTool / P3-7 HighlighterTool / P3-8 键盘快捷键
**验收：可选择/移动/缩放/删除元素，支持箭头、文本、橡皮擦**

### Phase 4：图层 & 历史 & 性能
P4-1 HistoryManager+Command / P4-2 具体命令 / P4-3 集成 undo/redo / P4-4 CanvasLayer+LayerManager / P4-5 图层离屏缓存 / P4-6 集成渲染管线 / P4-7 QuadTree / P4-8 集成视口裁剪 / P4-9 指针事件节流
**验收：多图层管理、撤销重做、1000+ 元素保持 60fps**

### Phase 5：高级功能
P5-1 ImageElement（异步解码）/ P5-2 JSON 序列化 / P5-3 CanvasDocument 文档模型 / P5-4 小地图 / P5-5 缩放控制面板 / P5-6 zoomToFit / P5-7 LOD 分级
**验收：功能完整，支持持久化和图片元素**

### Phase 6：扩展能力 & 发布
P6-1 自定义工具扩展 API / P6-2 自定义元素注册 / P6-3 PNG 导出 / P6-4 SVG 导出 / P6-5 Web 平台验证 / P6-6 Windows 平台验证 / P6-7 Example App / P6-8 API 文档+README / P6-9 单元测试+Widget 测试
**验收：可作为独立 SDK 发布，支持自定义扩展**

## 十四、技术依赖

| 依赖 | 用途 | 说明 |
|:---|:---|:---|
| flutter | SDK | 核心框架 |
| uuid ^4.0.0 | ID 生成 | 元素/图层唯一标识（**唯一外部依赖**） |

## 十五、已知问题修正清单（源自方案3分析）

| 问题 | 位置 | 修正方案 |
|:---|:---|:---|
| TickerProvider 问题 | InertiaScrollController | Widget 层通过 SingleTickerProviderStateMixin 提供 Ticker |
| canvasCenter 硬编码 | _getCanvasCenter() 返回 Offset(400,300) | viewportSize 由 Widget 层注入，动态计算 |
| ScaleUpdateDetails.scale 语义错误 | handleScaleUpdate | 不依赖 ScaleGestureRecognizer 的累计 scale；自行记录双指起始跨度 |
| Size.toOffset() 不存在 | getVisibleArea() | 使用 Offset(size.width, size.height) |
| 线程安全 | 绘制操作 | 序列化与导出为纯计算，不共享可变状态 |
| Web 平台 dart:ui.Image | 离屏缓存 | 图层缓存采用 ui.Picture（Web/CanvasKit 均安全），规避 toImage 路径 |

## 十六、测试策略

| 测试类型 | 覆盖范围 |
|:---|:---|
| 单元测试 | CanvasTransform 坐标转换、HistoryManager 撤销重做、LayerManager、QuadTree、PathSimplifier、元素序列化往返 |
| Widget 测试 | InfiniteCanvasWidget 渲染、手势交互、工具切换 |
| 集成测试 | 端到端绘制流程（后续可加） |
| 黄金测试 | 各元素渲染截图对比（后续可加） |

## 十七、技术决策记录

| 决策 | 选项 | 选择 | 理由 |
|:---|:---|:---|:---|
| 渲染方案 | CustomPainter / RenderObject / CanvasKit | CustomPainter | 简单直观，与 Widget 树集成好 |
| 坐标系统 | 二层 / 三层 | 三层 | 概念更清晰，便于元素局部变换 |
| 元素模型 | 可变 / 不可变 | 不可变 + copyWith | 状态管理安全，便于 undo/redo |
| 渲染器分离 | 元素自绘 / 独立渲染器 | 独立渲染器注册 | 扩展性最优，支持自定义元素 |
| 历史模式 | 快照 / Command | Command | 内存效率高，支持增量操作 |
| 空间索引 | 四叉树 / R-Tree / 网格 | 四叉树 | 动态元素表现好，复杂度适中 |
| 状态管理 | ChangeNotifier / Riverpod / Bloc | ChangeNotifier | 底层库最小依赖，上层可封装 |
| 路径简化 | RDP / Visvalingam / 不简化 | RDP | 经典算法，实时性好 |
| 序列化格式 | JSON / Protobuf / 自定义二进制 | JSON | 调试方便，跨平台兼容 |
| 手势方案 | GestureDetector / RawGestureDetector | Listener 原始指针 + 自研仲裁 | 规避手势竞技场语义陷阱，精确控制多指/滚轮/键盘 |

---

## 附录 A：实施决策与偏差记录（本 SDK 落地时补充）

| # | 决策点 | 决策 | 理由 |
|:---|:---|:---|:---|
| D1 | Command 签名 | `CanvasState execute(CanvasState)` / `undo` 返回新状态（原方案草图 void） | CanvasState 不可变原则的自然推论；状态替换而非原地修改 |
| D2 | CanvasLayer 不冗余存 elementIds | 元素以 `layerId` 字段归属图层 | 单一数据源，避免双簿记不一致 |
| D3 | 图层操作与选择不进撤销栈 | 仅元素变更进历史（Add/Remove/Move/Transform/Style/Batch） | 与方案文件树（6 个命令文件）一致；图层撤销留待后续 |
| D4 | PanTool 手势路由 | 工具声明 `consumesViewGestures`，手势层直接切换为平移模式 | 工具仅持有 CanvasController，无法操作视图控制器；层级更清晰 |
| D5 | 选中装饰屏幕空间绘制 | 边框/手柄在 restore 后按屏幕坐标绘制，手柄恒定像素大小 | 任意缩放下手柄可点选性一致 |
| D6 | 图层缓存用 ui.Picture | PictureRecorder → Picture（原方案 ui.Image） | Web 平台安全（已知问题#6）；免 toImage 开销 |
| D7 | 滚轮语义 | Ctrl+滚轮=焦点缩放；裸滚轮=平移；触控板 PanZoom 原生支持 | 桌面端惯例（Figma/Excalidraw） |
| D8 | SelectTool 空区拖拽=框选 | 平移靠空格/中键/PanTool/滚轮/双指；工具不消费时回退平移（方案 Level 3） | 保留框选能力，回退平移兜底 |
| D9 | scaleElement 支持非等比 | `scaleElement(double fx, {double? fy, Offset? pivot})` | 8 向缩放手柄需要分轴缩放 |
| D10 | 四叉树惰性重建 | 元素 ≤200 线性扫描；>200 时改动标脏、下次查询重建 | 拖拽期间状态不变（仅预览），重建成本摊薄 |
| D11 | 手势实现 | Listener 原始指针 + 自研多指/滚轮/敲击检测（原方案 RawGestureDetector） | 规避 ScaleUpdateDetails.scale 累计值陷阱（已知问题#3），完全掌控竞技场 |
| D12 | 平台通道三件套 | 实现为最小兼容桩（platform interface + method channel + web） | 原方案标注"已有"，实际仓库为空；保留结构便于未来扩展 |
| D13 | 元素 copyWith 支持改 id | 各元素 copyWith 增加可选 `String? id` | 复制元素（duplicate）需要换 id 的深拷贝 |
| D14 | 新增 zoom_controls_widget.dart | 计划 P5-5 提及但目录树未列 | 缩放控制面板需要落位 |

## 附录 B：阶段完成检查清单

- [x] Phase 0：项目初始化（flutter create、pubspec、uuid 依赖）
- [x] Phase 1：核心骨架（变换/状态/控制器/绘制/网格/Widget/手势/导出）
- [x] Phase 2：绘图能力（7 类元素+渲染器、工具系统、基础绘图工具、视口裁剪）
- [x] Phase 3：交互增强（选择系统、8 向缩放手柄、箭头/文本/橡皮/荧光笔、快捷键）
- [x] Phase 4：图层 & 历史 & 性能（命令模式历史、图层+离屏缓存、四叉树、事件节流）
- [x] Phase 5：高级功能（图片元素、JSON 序列化、小地图、缩放面板、zoomToFit、LOD）
- [x] Phase 6：扩展 & 发布（自定义工具/元素注册、PNG/SVG 导出、Example、README、测试）
