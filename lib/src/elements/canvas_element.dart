import 'dart:ui';

/// 画布元素抽象基类 — 不可变对象。
///
/// 所有元素为不可变对象：修改通过 [copyWith] / [translate] / [scaleElement]
/// 返回新实例，保证状态管理安全并简化撤销/重做。
abstract class CanvasElement {
  const CanvasElement({
    required this.id,
    required this.layerId,
    this.visible = true,
    this.opacity = 1.0,
    this.zIndex = 0,
  });

  /// 元素唯一标识（UUID）。
  final String id;

  /// 元素类型标识（渲染器与序列化工厂的注册键）。
  String get type;

  /// 所属图层 ID。
  final String layerId;

  /// 是否可见。
  final bool visible;

  /// 透明度 0.0 ~ 1.0。
  final double opacity;

  /// 图层内层级排序（大值在上）。
  final int zIndex;

  /// 世界坐标系下的包围盒。
  Rect get bounds;

  /// 命中测试（世界坐标，[tolerance] 为屏幕容差换算后的世界距离）。
  bool hitTest(Offset worldPoint, {double tolerance = 5.0});

  /// 序列化为 JSON。
  Map<String, dynamic> toJson();

  /// 创建副本（各子类补充自身字段）。
  CanvasElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
  });

  /// 平移（返回新实例）。
  CanvasElement translate(Offset delta);

  /// 缩放（返回新实例）：[factorX] 为 X 轴缩放系数，[factorY] 缺省时等比；
  /// [pivot] 为缩放锚点（世界坐标），缺省为包围盒中心。
  CanvasElement scaleElement(double factorX, {double? factorY, Offset? pivot});

  /// 公共字段序列化（子类 toJson 中合并调用）。
  Map<String, dynamic> commonJson() => {
        'id': id,
        'type': type,
        'layerId': layerId,
        'visible': visible,
        'opacity': opacity,
        'zIndex': zIndex,
      };
}
