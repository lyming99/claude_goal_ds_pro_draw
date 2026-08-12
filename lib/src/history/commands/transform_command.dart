import '../canvas_command.dart';

/// 变换命令（缩放/拉伸等几何变换）。
class TransformCommand extends ElementSwapCommand {
  const TransformCommand({
    required super.elementId,
    required super.before,
    required super.after,
  });

  @override
  String get description => '变换元素';
}
