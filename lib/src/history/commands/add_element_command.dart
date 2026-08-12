import '../../canvas/canvas_state.dart';
import '../../elements/canvas_element.dart';
import '../canvas_command.dart';

/// 添加元素命令。
class AddElementCommand extends CanvasCommand {
  const AddElementCommand(this.element);

  /// 待添加的元素。
  final CanvasElement element;

  @override
  CanvasState execute(CanvasState state) => state.withElement(element);

  @override
  CanvasState undo(CanvasState state) => state.withoutElement(element.id);

  @override
  String get description => '添加元素';
}
