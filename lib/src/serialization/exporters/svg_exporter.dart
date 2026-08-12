import 'dart:ui';

import '../../elements/arrow_element.dart';
import '../../elements/canvas_element.dart';
import '../../elements/ellipse_element.dart';
import '../../elements/line_element.dart';
import '../../elements/path_element.dart';
import '../../elements/rect_element.dart';
import '../../elements/text_element.dart';
import '../../canvas/paint_style.dart';
import '../../utils/math_utils.dart';

/// SVG 导出：矢量格式（路径/直线/矩形/椭圆/箭头/文本）。
///
/// 图片元素不支持 SVG 表达，导出时以占位矩形标注。
class SvgExporter {
  SvgExporter._();

  /// 导出 SVG 字符串。
  static String export(
    List<CanvasElement> elements, {
    Rect? bounds,
    Color? background,
    double padding = 20,
  }) {
    final visible = elements.where((e) => e.visible).toList(growable: false);
    if (visible.isEmpty) {
      return _emptySvg();
    }
    final content =
        bounds ?? unionOfRects([for (final e in visible) e.bounds])!;
    final rect = content.inflate(padding);

    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'width="${rect.width.toStringAsFixed(2)}" '
        'height="${rect.height.toStringAsFixed(2)}" '
        'viewBox="${rect.left} ${rect.top} ${rect.width} ${rect.height}">',
      );
    if (background != null && background.a > 0) {
      buffer.writeln(
        '<rect x="${rect.left}" y="${rect.top}" width="${rect.width}" '
        'height="${rect.height}" fill="${_colorHex(background)}"/>',
      );
    }
    for (final element in visible) {
      buffer.writeln(_elementSvg(element));
    }
    buffer.writeln('</svg>');
    return buffer.toString();
  }

  static String _emptySvg() => '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<svg xmlns="http://www.w3.org/2000/svg" width="0" height="0"/>';

  static String _elementSvg(CanvasElement element) {
    final opacityAttr = element.opacity < 1.0
        ? ' opacity="${element.opacity.toStringAsFixed(3)}"'
        : '';
    switch (element) {
      case RectElement():
        final rect = element.rect;
        final rx = element.borderRadius.clamp(0.0, rect.shortestSide / 2).toDouble();
        final parts = <String>[
          '<rect x="${_n(rect.left)}" y="${_n(rect.top)}" '
              'width="${_n(rect.width)}" height="${_n(rect.height)}"'
              '${rx > 0 ? ' rx="${_n(rx)}"' : ''}',
          if (element.fill != null) ' fill="${_colorHex(element.fill!.color)}"'
          else ' fill="none"',
          _strokeAttrs(element.stroke),
          opacityAttr,
          '/>',
        ];
        return parts.join();
      case EllipseElement():
        final rect = element.rect;
        final parts = <String>[
          '<ellipse cx="${_n(rect.center.dx)}" cy="${_n(rect.center.dy)}" '
              'rx="${_n(rect.width / 2)}" ry="${_n(rect.height / 2)}"',
          if (element.fill != null) ' fill="${_colorHex(element.fill!.color)}"'
          else ' fill="none"',
          _strokeAttrs(element.stroke),
          opacityAttr,
          '/>',
        ];
        return parts.join();
      case LineElement():
        return '<line x1="${_n(element.start.dx)}" '
            'y1="${_n(element.start.dy)}" x2="${_n(element.end.dx)}" '
            'y2="${_n(element.end.dy)}"'
            '${_strokeAttrs(element.style)}$opacityAttr/>';
      case ArrowElement():
        return _arrowSvg(element, opacityAttr);
      case PathElement():
        return '<polyline points="${[
          for (final p in element.points)
            '${_n(p.position.dx)},${_n(p.position.dy)}',
        ].join(' ')}" fill="none"${_strokeAttrs(element.style)}$opacityAttr/>';
      case TextElement():
        final style = element.style;
        final weight = style.fontWeight == null
            ? ''
            : ' font-weight="${style.fontWeight!.value}"';
        final italic = style.fontStyle == FontStyle.italic
            ? ' font-style="italic"'
            : '';
        final family = style.fontFamily == null
            ? ''
            : ' font-family="${escapeXml(style.fontFamily!)}"';
        return '<text x="${_n(element.position.dx)}" '
            'y="${_n(element.position.dy + (style.fontSize ?? 24))}" '
            'font-size="${_n(style.fontSize ?? 24)}"'
            '$weight$italic$family'
            ' fill="${_colorHex(style.color ?? const Color(0xFF000000))}"'
            '$opacityAttr>${escapeXml(element.text)}</text>';
      default:
        // 图片等不支持的类型：占位矩形。
        final rect = element.bounds;
        return '<rect x="${_n(rect.left)}" y="${_n(rect.top)}" '
            'width="${_n(rect.width)}" height="${_n(rect.height)}" '
            'fill="none" stroke="#999999" stroke-dasharray="4 4" '
            'stroke-width="1"$opacityAttr/>';
    }
  }

  static String _arrowSvg(ArrowElement element, String opacityAttr) {
    final parts = <String>[];
    final delta = element.end - element.start;
    final length = delta.distance;
    if (length == 0) {
      return '';
    }
    final unit = delta / length;
    final headSize = element.endHead.size;
    final lineEnd =
        element.end - unit * (headSize * (element.endHead.type == ArrowHeadType.circle ? 0.4 : 0.8));
    final lineStart =
        element.start + unit * (element.startHead.size * 0.8);
    parts.add('<line x1="${_n(lineStart.dx)}" y1="${_n(lineStart.dy)}" '
        'x2="${_n(lineEnd.dx)}" y2="${_n(lineEnd.dy)}"'
        '${_strokeAttrs(element.style)}$opacityAttr/>');
    if (element.endHead.type == ArrowHeadType.arrow ||
        element.endHead.type == ArrowHeadType.triangle) {
      final perp = Offset(-unit.dy, unit.dx);
      final base = element.end - unit * headSize;
      final left = base + perp * headSize * 0.6;
      final right = base - perp * headSize * 0.6;
      parts.add('<polygon points="${_n(element.end.dx)},${_n(element.end.dy)} '
          '${_n(left.dx)},${_n(left.dy)} ${_n(right.dx)},${_n(right.dy)}" '
          'fill="${_colorHex(element.style.color)}"$opacityAttr/>');
    }
    return parts.join('\n');
  }

  static String _strokeAttrs(PaintStyle style) {
    final dash = style.dashPattern == null || style.dashPattern!.isEmpty
        ? ''
        : ' stroke-dasharray="${style.dashPattern!.map(_n).join(' ')}"';
    return ' stroke="${_colorHex(style.color)}"'
        ' stroke-width="${_n(style.strokeWidth)}"'
        '${style.strokeCap == StrokeCap.round ? ' stroke-linecap="round"' : ''}'
        '${style.strokeJoin == StrokeJoin.round ? ' stroke-linejoin="round"' : ''}'
        '$dash';
  }

  static String _colorHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  static String _n(double value) =>
      value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toStringAsFixed(2);
}
