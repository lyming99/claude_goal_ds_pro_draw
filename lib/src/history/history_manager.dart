import '../canvas/canvas_state.dart';
import 'canvas_command.dart';

/// 历史管理器：撤销/重做双栈。
class HistoryManager {
  HistoryManager({this.maxHistory = 100});

  /// 最大历史记录数。
  final int maxHistory;

  final List<CanvasCommand> _undoStack = [];
  final List<CanvasCommand> _redoStack = [];

  /// 是否可撤销。
  bool get canUndo => _undoStack.isNotEmpty;

  /// 是否可重做。
  bool get canRedo => _redoStack.isNotEmpty;

  /// 撤销栈深度。
  int get undoCount => _undoStack.length;

  /// 重做栈深度。
  int get redoCount => _redoStack.length;

  /// 执行命令：应用并压入撤销栈（清空重做栈）。
  CanvasState execute(CanvasCommand command, CanvasState state) {
    final next = command.execute(state);
    _undoStack.add(command);
    if (_undoStack.length > maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    return next;
  }

  /// 撤销：弹出撤销栈顶并应用 undo。
  CanvasState undo(CanvasState state) {
    if (_undoStack.isEmpty) {
      return state;
    }
    final command = _undoStack.removeLast();
    _redoStack.add(command);
    return command.undo(state);
  }

  /// 重做：弹出重做栈顶并应用 execute。
  CanvasState redo(CanvasState state) {
    if (_redoStack.isEmpty) {
      return state;
    }
    final command = _redoStack.removeLast();
    _undoStack.add(command);
    return command.execute(state);
  }

  /// 清空历史。
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }
}
