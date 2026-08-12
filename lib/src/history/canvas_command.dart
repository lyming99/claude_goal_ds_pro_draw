import '../canvas/canvas_state.dart';
import '../elements/canvas_element.dart';

/// 可撤销的操作命令。
///
/// 由于 [CanvasState] 不可变（SPEC 附录 D1），execute / undo 均返回
/// 新状态，由控制器整体替换。
abstract class CanvasCommand {
  const CanvasCommand();
  /// 执行命令，返回新状态。
  CanvasState execute(CanvasState state);

  /// 撤销命令，返回新状态。
  CanvasState undo(CanvasState state);

  /// 操作描述（用于 UI 显示）。
  String get description;
}

/// 元素替换型命令的公共基类：执行与撤销互为正反操作。
abstract class ElementSwapCommand extends CanvasCommand {
  const ElementSwapCommand({
    required this.elementId,
    required this.before,
    required this.after,
  });

  /// 目标元素 ID。
  final String elementId;

  /// 修改前的元素快照。
  final CanvasElement before;

  /// 修改后的元素快照。
  final CanvasElement after;

  @override
  CanvasState execute(CanvasState state) => state.withElement(after);

  @override
  CanvasState undo(CanvasState state) => state.withElement(before);
}
