import 'dart:ui';

import '../../elements/canvas_element.dart';
import '../canvas_command.dart';

/// 移动元素命令。
class MoveElementCommand extends ElementSwapCommand {
  const MoveElementCommand({
    required super.elementId,
    required super.before,
    required super.after,
  });

  /// 便捷构造：按位移量生成前后快照。
  factory MoveElementCommand.byDelta(CanvasElement element, Offset delta) =>
      MoveElementCommand(
        elementId: element.id,
        before: element,
        after: element.translate(delta),
      );

  @override
  String get description => '移动元素';
}
