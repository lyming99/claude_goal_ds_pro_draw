/// 跨平台文件保存：桌面端写入 Downloads，Web 端触发浏览器下载。
///
/// 条件导入：IO（Windows/macOS/Linux/Android/iOS）→ file_export_io.dart；
/// Web → file_export_web.dart；其余 → 桩实现（抛错）。
library;

export 'file_export_stub.dart'
    if (dart.library.io) 'file_export_io.dart'
    if (dart.library.js_interop) 'file_export_web.dart';
