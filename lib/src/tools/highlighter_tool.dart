import 'package:flutter/material.dart';

import '../canvas/paint_style.dart';
import 'brush_settings.dart';
import 'pen_tool.dart';

/// 荧光笔工具：半透明宽笔触。
class HighlighterTool extends PenTool {
  static const String toolId = 'highlighter';

  @override
  String get id => toolId;

  @override
  String get name => '荧光笔';

  @override
  IconData get icon => Icons.border_color_outlined;

  @override
  PaintStyle resolveStyle(BrushSettings brush) {
    final width = brush.width * 8;
    return PaintStyle(
      color: brush.color,
      strokeWidth: width < 16 ? 16 : width,
    );
  }

  @override
  double resolveOpacity(BrushSettings brush) {
    final opacity = brush.opacity * 0.35;
    return opacity.clamp(0.1, 1.0);
  }
}
