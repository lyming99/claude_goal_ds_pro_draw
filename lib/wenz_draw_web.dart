import 'wenz_draw_platform_interface.dart';

/// Web 平台实现（兼容桩）。
///
/// 核心渲染基于 CanvasKit / HTML 渲染器，无需额外平台代码。
/// 注意：为避免引入 flutter_web_plugins（仅 Web 可编译），
/// [registerWith] 的参数使用 Object 而非 Registrar。
class WebWenzDraw extends WenzDrawPlatformInterface {
  /// 注册为默认平台实现。
  static void registerWith(Object registrar) {
    WenzDrawPlatformInterface.instance = WebWenzDraw();
  }

  @override
  Future<String?> getPlatformVersion() async => 'web';
}
