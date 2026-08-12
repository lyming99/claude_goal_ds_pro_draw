import 'package:flutter/services.dart';

import 'wenz_draw_platform_interface.dart';

/// MethodChannel 平台实现（兼容桩）。
///
/// 当前 SDK 纯 Dart 实现，无原生调用；通道保留用于未来扩展
/// （如原生图片编解码、系统级导出）。
class MethodChannelWenzDraw extends WenzDrawPlatformInterface {
  /// 通道名。
  static const MethodChannel _channel = MethodChannel('wenz_draw');

  @override
  Future<String?> getPlatformVersion() async {
    try {
      return await _channel.invokeMethod<String>('getPlatformVersion');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
