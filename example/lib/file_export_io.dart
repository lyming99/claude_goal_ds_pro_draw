import 'dart:io';

/// 桌面端/移动端：保存到 Downloads 目录（不存在则退回当前目录）。
Future<String?> saveFile(
  String filename,
  List<int> bytes, {
  String mimeType = 'application/octet-stream',
}) async {
  String? dir;
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'];
  if (home != null) {
    final downloads = Directory('$home${Platform.pathSeparator}Downloads');
    if (downloads.existsSync()) {
      dir = downloads.path;
    }
  }
  dir ??= Directory.current.path;
  final file = File('$dir${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
