
import 'package:flutter/painting.dart';

import 'canvas_element.dart';
import 'element_renderer.dart';

/// 文本元素。
class TextElement extends CanvasElement {
  const TextElement({
    required super.id,
    required super.layerId,
    super.visible,
    super.opacity,
    super.zIndex,
    required this.position,
    required this.text,
    this.style = const TextStyle(fontSize: 24, color: Color(0xFF000000)),
    this.textDirection = TextDirection.ltr,
  });

  @override
  String get type => 'text';

  /// 文本左上角位置（世界坐标）。
  final Offset position;

  /// 文本内容。
  final String text;

  /// 文本样式。
  final TextStyle style;

  /// 文本方向。
  final TextDirection textDirection;

  /// 布局后的文本尺寸。
  Size get _textSize {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
    )..layout();
    return painter.size;
  }

  @override
  Rect get bounds => position & _textSize;

  @override
  bool hitTest(Offset worldPoint, {double tolerance = 5.0}) =>
      bounds.inflate(tolerance).contains(worldPoint);

  @override
  TextElement copyWith({
    String? id,
    String? layerId,
    bool? visible,
    double? opacity,
    int? zIndex,
    Offset? position,
    String? text,
    TextStyle? style,
    TextDirection? textDirection,
  }) =>
      TextElement(
        id: id ?? this.id,
        layerId: layerId ?? this.layerId,
        visible: visible ?? this.visible,
        opacity: opacity ?? this.opacity,
        zIndex: zIndex ?? this.zIndex,
        position: position ?? this.position,
        text: text ?? this.text,
        style: style ?? this.style,
        textDirection: textDirection ?? this.textDirection,
      );

  @override
  TextElement translate(Offset delta) => copyWith(position: position + delta);

  @override
  TextElement scaleElement(double factorX, {double? factorY, Offset? pivot}) {
    final fy = factorY ?? factorX;
    final anchor = pivot ?? bounds.center;
    final newPosition = Offset(
      anchor.dx + (position.dx - anchor.dx) * factorX,
      anchor.dy + (position.dy - anchor.dy) * fy,
    );
    return copyWith(
      position: newPosition,
      style: style.copyWith(fontSize: (style.fontSize ?? 24) * fy),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        ...commonJson(),
        'position': {'x': position.dx, 'y': position.dy},
        'text': text,
        'textDirection': textDirection.index,
        'style': {
          'fontSize': style.fontSize ?? 24,
          'color': (style.color ?? const Color(0xFF000000)).toARGB32(),
          if (style.fontWeight != null)
            'fontWeight': FontWeight.values.indexOf(style.fontWeight!),
          if (style.fontFamily != null) 'fontFamily': style.fontFamily,
          'italic': style.fontStyle == FontStyle.italic,
        },
      };

  static TextElement fromJson(Map<String, dynamic> json) {
    final s = (json['style'] as Map?)?.cast<String, dynamic>();
    final position = json['position'] as Map?;
    return TextElement(
      id: json['id'] as String,
      layerId: json['layerId'] as String? ?? '',
      visible: json['visible'] as bool? ?? true,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      position: Offset(
        (position?['x'] as num?)?.toDouble() ?? 0,
        (position?['y'] as num?)?.toDouble() ?? 0,
      ),
      text: json['text'] as String? ?? '',
      textDirection: TextDirection.values[json['textDirection'] as int? ?? 0],
      style: TextStyle(
        fontSize: (s?['fontSize'] as num?)?.toDouble() ?? 24,
        color: Color(s?['color'] as int? ?? 0xFF000000),
        fontWeight: s?['fontWeight'] is int
            ? FontWeight.values[s!['fontWeight'] as int]
            : null,
        fontFamily: s?['fontFamily'] as String?,
        fontStyle:
            s?['italic'] == true ? FontStyle.italic : FontStyle.normal,
      ),
    );
  }
}

/// 文本渲染器。
class TextElementRenderer extends ElementRenderer<TextElement> {
  @override
  void render(Canvas canvas, TextElement element) {
    final painter = TextPainter(
      text: TextSpan(text: element.text, style: element.style),
      textDirection: element.textDirection,
    )..layout();
    painter.paint(canvas, element.position);
  }
}
