import 'dart:math' as math;
import 'dart:ui';

/// 惯性滚动（fling）：指数衰减速度模型。
///
/// Ticker 由 Widget 层通过 SingleTickerProviderStateMixin 提供并驱动
/// [step]（修正方案3分析的 TickerProvider 问题——控制器不持有 Ticker）。
class InertiaScrollController {
  Offset _velocity = Offset.zero;

  /// 是否仍在惯性滚动中。
  bool get isActive => _velocity.distance > _stopThreshold;

  /// 当前速度（px/s）。
  Offset get velocity => _velocity;

  /// 停止阈值（px/s）。
  static const double _stopThreshold = 30.0;

  /// 衰减系数（1/s）。
  static const double _decay = 4.5;

  /// 开始惯性滚动。
  void start(Offset velocity) {
    _velocity = velocity;
  }

  /// 取消。
  void cancel() {
    _velocity = Offset.zero;
  }

  /// 推进一帧，返回本帧位移（px）。
  Offset step(Duration elapsed) {
    if (!isActive) {
      _velocity = Offset.zero;
      return Offset.zero;
    }
    final dt = elapsed.inMicroseconds / 1e6;
    final delta = _velocity * dt;
    _velocity = _velocity * math.exp(-_decay * dt);
    if (!isActive) {
      _velocity = Offset.zero;
    }
    return delta;
  }
}
