import '../canvas_command.dart';

/// 样式修改命令（颜色/线宽/文本内容等属性变更）。
class StyleChangeCommand extends ElementSwapCommand {
  const StyleChangeCommand({
    required super.elementId,
    required super.before,
    required super.after,
  });

  @override
  String get description => '修改样式';
}
