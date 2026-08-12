/// 不支持的平台：保存操作抛出。
Future<String?> saveFile(
  String filename,
  List<int> bytes, {
  String mimeType = 'application/octet-stream',
}) {
  throw UnsupportedError('当前平台不支持文件保存');
}
