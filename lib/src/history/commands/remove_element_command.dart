import '../../canvas/canvas_state.dart';
import '../../elements/canvas_element.dart';
import '../canvas_command.dart';

/// 删除元素命令（撤销时恢复原元素）。
class RemoveElementCommand extends CanvasCommand {
  const RemoveElementCommand(this.element);

  /// 被删除的元素（保存快照用于撤销恢复）。
  final CanvasElement element;

  @override
  CanvasState execute(CanvasState state) => state.withoutElement(element.id);

  @override
  CanvasState undo(CanvasState state) => state.withElement(element);

  @override
  String get description => '删除元素';
}
