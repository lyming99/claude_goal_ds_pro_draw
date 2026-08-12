import 'wenz_draw_method_channel.dart';

/// 平台接口：为未来原生能力（如系统文件访问、剪贴板图片等）预留的扩展点。
///
/// 无限画布核心为纯 Dart 实现，不依赖平台通道；此接口保持与
/// 原插件骨架的兼容性（SPEC 附录 D12）。
abstract class WenzDrawPlatformInterface {
  /// 当前平台实现实例。
  static WenzDrawPlatformInterface? _instance;

  static WenzDrawPlatformInterface get instance =>
      _instance ??= MethodChannelWenzDraw();

  static set instance(WenzDrawPlatformInterface value) {
    _instance = value;
  }

  /// 获取宿主平台版本信息（如 'Windows 11'）。
  Future<String?> getPlatformVersion() async => null;
}
