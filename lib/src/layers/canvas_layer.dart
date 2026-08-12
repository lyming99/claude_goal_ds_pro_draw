import 'dart:ui' as ui;

/// 画布图层：不可变配置 + 可变离屏缓存（性能优化）。
///
/// 配置字段（名称/可见/锁定/透明度/混合模式）通过 [copyWith] 修改；
/// 缓存字段（Picture 离屏缓存）随渲染管线维护，图层内容变化时 [markDirty]。
class CanvasLayer {
  CanvasLayer({
    required this.id,
    this.name = '图层',
    this.isVisible = true,
    this.isLocked = false,
    this.opacity = 1.0,
    this.blendMode = ui.BlendMode.srcOver,
  });

  /// 图层唯一标识。
  final String id;

  /// 图层名称。
  final String name;

  /// 是否可见。
  final bool isVisible;

  /// 是否锁定（锁定图层不可编辑）。
  final bool isLocked;

  /// 透明度 0.0 ~ 1.0。
  final double opacity;

  /// 混合模式。
  final ui.BlendMode blendMode;

  /// 离屏缓存（PictureRecorder 产物）。
  ui.Picture? _cachedPicture;

  bool _isDirty = true;

  /// 缓存是否失效。
  bool get isDirty => _isDirty;

  /// 当前缓存内容（可能为 null）。
  ui.Picture? get cachedPicture => _cachedPicture;

  /// 标记内容变化，缓存失效。
  void markDirty() {
    _isDirty = true;
  }

  /// 写入缓存。
  void cache(ui.Picture picture) {
    _cachedPicture = picture;
    _isDirty = false;
  }

  /// 清除缓存。
  void clearCache() {
    _cachedPicture = null;
    _isDirty = true;
  }

  CanvasLayer copyWith({
    String? name,
    bool? isVisible,
    bool? isLocked,
    double? opacity,
    ui.BlendMode? blendMode,
  }) =>
      CanvasLayer(
        id: id,
        name: name ?? this.name,
        isVisible: isVisible ?? this.isVisible,
        isLocked: isLocked ?? this.isLocked,
        opacity: opacity ?? this.opacity,
        blendMode: blendMode ?? this.blendMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'visible': isVisible,
        'locked': isLocked,
        'opacity': opacity,
        'blendMode': blendMode.index,
      };

  static CanvasLayer fromJson(Map<String, dynamic> json) => CanvasLayer(
        id: json['id'] as String,
        name: json['name'] as String? ?? '图层',
        isVisible: json['visible'] as bool? ?? true,
        isLocked: json['locked'] as bool? ?? false,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        blendMode: _blendModeFromIndex(json['blendMode'] as int?),
      );

  static ui.BlendMode _blendModeFromIndex(int? index) {
    if (index == null || index < 0 || index >= ui.BlendMode.values.length) {
      return ui.BlendMode.srcOver;
    }
    return ui.BlendMode.values[index];
  }

  @override
  String toString() =>
      'CanvasLayer($id, $name, visible: $isVisible, locked: $isLocked)';
}
