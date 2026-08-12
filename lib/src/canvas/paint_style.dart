import 'dart:ui';

/// 画笔样式模型：描边颜色 / 线宽 / 虚线 / 端点与连接样式。
class PaintStyle {
  const PaintStyle({
    this.color = const Color(0xFF000000),
    this.strokeWidth = 2.0,
    this.dashPattern,
    this.strokeCap = StrokeCap.round,
    this.strokeJoin = StrokeJoin.round,
  });

  /// 颜色。
  final Color color;

  /// 线宽（世界坐标单位）。
  final double strokeWidth;

  /// 虚线样式（如 [6, 4]），null 表示实线。
  final List<double>? dashPattern;

  /// 端点样式。
  final StrokeCap strokeCap;

  /// 连接样式。
  final StrokeJoin strokeJoin;

  PaintStyle copyWith({
    Color? color,
    double? strokeWidth,
    List<double>? dashPattern,
    StrokeCap? strokeCap,
    StrokeJoin? strokeJoin,
  }) =>
      PaintStyle(
        color: color ?? this.color,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        dashPattern: dashPattern ?? this.dashPattern,
        strokeCap: strokeCap ?? this.strokeCap,
        strokeJoin: strokeJoin ?? this.strokeJoin,
      );

  /// 转换为描边 Paint（style = stroke）。
  Paint toPaint() => Paint()
    ..color = color
    ..strokeWidth = strokeWidth
    ..style = PaintingStyle.stroke
    ..strokeCap = strokeCap
    ..strokeJoin = strokeJoin;

  /// 转换为填充 Paint（style = fill）。
  Paint toFillPaint() => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  Map<String, dynamic> toJson() => {
        'color': color.toARGB32(),
        'strokeWidth': strokeWidth,
        if (dashPattern != null) 'dashPattern': dashPattern,
        'strokeCap': strokeCap.index,
        'strokeJoin': strokeJoin.index,
      };

  static PaintStyle fromJson(Map<String, dynamic> json) => PaintStyle(
        color: Color(json['color'] as int? ?? 0xFF000000),
        strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 2.0,
        dashPattern: (json['dashPattern'] as List?)
            ?.map((e) => (e as num).toDouble())
            .toList(),
        strokeCap: StrokeCap.values[json['strokeCap'] as int? ?? 1],
        strokeJoin: StrokeJoin.values[json['strokeJoin'] as int? ?? 1],
      );

  @override
  bool operator ==(Object other) =>
      other is PaintStyle &&
      other.color == color &&
      other.strokeWidth == strokeWidth &&
      other.strokeCap == strokeCap &&
      other.strokeJoin == strokeJoin &&
      _listEquals(other.dashPattern, dashPattern);

  @override
  int get hashCode =>
      Object.hash(color, strokeWidth, strokeCap, strokeJoin, dashPattern);

  static bool _listEquals(List<double>? a, List<double>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
