import '../../canvas/canvas_state.dart';
import '../canvas_command.dart';

/// 批量命令：将多个命令合并为一个原子操作（如框选删除、多元素移动）。
class BatchCommand extends CanvasCommand {
  const BatchCommand(this.commands, {this.description = '批量操作'});

  /// 子命令列表（按执行顺序）。
  final List<CanvasCommand> commands;

  @override
  final String description;

  @override
  CanvasState execute(CanvasState state) {
    var next = state;
    for (final command in commands) {
      next = command.execute(next);
    }
    return next;
  }

  @override
  CanvasState undo(CanvasState state) {
    var next = state;
    for (final command in commands.reversed) {
      next = command.undo(next);
    }
    return next;
  }
}
