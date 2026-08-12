import 'dart:ui';

import '../rendering/grid_renderer.dart';
import 'canvas_transform.dart';

/// 无限画布配置项。
class InfiniteCanvasConfig {
  const InfiniteCanvasConfig({
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.showGrid = true,
    this.gridType = GridType.dots,
    this.gridColor = const Color(0xFFDDDDDD),
    this.gridBaseSize = 50,
    this.initialTransform = CanvasTransform.identity,
    this.enableFling = true,
    this.showMinimap = false,
    this.showZoomControls = false,
    this.showZoomIndicator = true,
    this.enableLod = true,
    this.lodScaleThreshold = 0.25,
  });

  /// 画布背景色。
  final Color backgroundColor;

  /// 是否显示网格。
  final bool showGrid;

  /// 网格类型。
  final GridType gridType;

  /// 网格颜色。
  final Color gridColor;

  /// 网格基础尺寸（世界坐标单位，缩放 1.0 时）。
  final double gridBaseSize;

  /// 初始视图变换。
  final CanvasTransform initialTransform;

  /// 是否启用惯性滚动。
  final bool enableFling;

  /// 是否显示小地图。
  final bool showMinimap;

  /// 是否显示缩放控制面板。
  final bool showZoomControls;

  /// 是否显示缩放百分比指示。
  final bool showZoomIndicator;

  /// 是否启用 LOD 分级渲染（极小缩放时色块替代细节）。
  final bool enableLod;

  /// LOD 生效的缩放阈值（低于该缩放比时简化渲染）。
  final double lodScaleThreshold;

  InfiniteCanvasConfig copyWith({
    Color? backgroundColor,
    bool? showGrid,
    GridType? gridType,
    Color? gridColor,
    double? gridBaseSize,
    CanvasTransform? initialTransform,
    bool? enableFling,
    bool? showMinimap,
    bool? showZoomControls,
    bool? showZoomIndicator,
    bool? enableLod,
    double? lodScaleThreshold,
  }) =>
      InfiniteCanvasConfig(
        backgroundColor: backgroundColor ?? this.backgroundColor,
        showGrid: showGrid ?? this.showGrid,
        gridType: gridType ?? this.gridType,
        gridColor: gridColor ?? this.gridColor,
        gridBaseSize: gridBaseSize ?? this.gridBaseSize,
        initialTransform: initialTransform ?? this.initialTransform,
        enableFling: enableFling ?? this.enableFling,
        showMinimap: showMinimap ?? this.showMinimap,
        showZoomControls: showZoomControls ?? this.showZoomControls,
        showZoomIndicator: showZoomIndicator ?? this.showZoomIndicator,
        enableLod: enableLod ?? this.enableLod,
        lodScaleThreshold: lodScaleThreshold ?? this.lodScaleThreshold,
      );
}
