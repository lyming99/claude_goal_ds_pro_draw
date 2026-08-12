import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../canvas/canvas_controller.dart';
import '../gestures/inertia_scroll.dart';
import 'canvas_transform.dart';

/// 视图变换控制器：平移 / 缩放 / 惯性滚动 + 坐标转换。
///
/// 只负责 Screen ↔ World 视图变换；元素内容由 [canvasController] 管理。
class InfiniteCanvasController extends ChangeNotifier {
  InfiniteCanvasController({required this.canvasController});

  /// 核心画布控制器（元素内容）。
  final CanvasController canvasController;

  /// 缩放限制（与 CanvasTransform 一致）。
  static const double minScale = CanvasTransform.minScale;
  static const double maxScale = CanvasTransform.maxScale;

  CanvasTransform _transform = CanvasTransform.identity;
  Size? _viewportSize;
  final InertiaScrollController _inertia = InertiaScrollController();

  /// 当前视图变换。
  CanvasTransform get transform => _transform;

  /// 视口尺寸（由 Widget 层注入）。
  Size? get viewportSize => _viewportSize;

  /// 是否处于惯性滚动中。
  bool get isFlinging => _inertia.isActive;

  /// 视口在世界坐标系中的可见矩形（未注入视口尺寸时返回无限大）。
  Rect get visibleWorldRect =>
      _viewportSize == null ? Rect.largest : _transform.visibleWorldRect(_viewportSize!);

  /// 注入视口尺寸（由 InfiniteCanvasWidget 在布局完成后调用）。
  void setViewportSize(Size size) {
    if (_viewportSize == size) {
      return;
    }
    _viewportSize = size;
    notifyListeners();
  }

  /// 直接设置视图变换。
  void setTransform(CanvasTransform transform) {
    if (_transform == transform) {
      return;
    }
    _transform = transform;
    notifyListeners();
  }

  /// 平移。
  void pan(Offset delta) {
    if (delta == Offset.zero) {
      return;
    }
    setTransform(_transform.pan(delta));
  }

  /// 以焦点为中心缩放（[focalPoint] 为屏幕坐标，缺省视口中心）。
  void zoomTo(double newScale, {Offset? focalPoint}) {
    final focal = focalPoint ?? (_viewportSize?.center(Offset.zero) ?? Offset.zero);
    setTransform(_transform.zoomTo(newScale, focal));
  }

  /// 放大一档（1.25x）。
  void zoomIn() => zoomTo(_transform.scale * 1.25);

  /// 缩小一档（0.8x）。
  void zoomOut() => zoomTo(_transform.scale * 0.8);

  /// 重置视图（scale=1，offset=0）。
  void resetView() => setTransform(CanvasTransform.identity);

  /// 适应内容：缩放平移至 [contentBounds] 居中显示。
  void zoomToFit(
    Rect contentBounds, {
    double padding = 60,
    double maxScale = 2.0,
    double minScale = CanvasTransform.minScale,
  }) {
    final viewport = _viewportSize;
    if (viewport == null || contentBounds.isEmpty) {
      return;
    }
    final available = Size(
      math.max(1.0, viewport.width - padding * 2),
      math.max(1.0, viewport.height - padding * 2),
    );
    final scale = math.min(
          available.width / contentBounds.width,
          available.height / contentBounds.height,
        )
        .clamp(minScale, maxScale)
        .toDouble();
    final offset =
        viewport.center(Offset.zero) - contentBounds.center * scale;
    setTransform(CanvasTransform(scale: scale, offset: offset));
  }

  /// 屏幕坐标 → 世界坐标。
  Offset screenToWorld(Offset screenPoint) =>
      _transform.screenToWorld(screenPoint);

  /// 世界坐标 → 屏幕坐标。
  Offset worldToScreen(Offset worldPoint) =>
      _transform.worldToScreen(worldPoint);

  /// 开始惯性滚动。
  void startFling(Offset velocity) {
    _inertia.start(velocity);
    notifyListeners();
  }

  /// 取消惯性滚动。
  void cancelFling() {
    if (!_inertia.isActive) {
      return;
    }
    _inertia.cancel();
    notifyListeners();
  }

  /// 推进惯性滚动一帧（由 Widget 层 Ticker 驱动）。
  void stepFling(Duration elapsed) {
    if (!_inertia.isActive) {
      return;
    }
    final delta = _inertia.step(elapsed);
    if (delta != Offset.zero) {
      setTransform(_transform.pan(delta));
    }
    if (!_inertia.isActive) {
      notifyListeners();
    }
  }
}
