import 'dart:convert';

import 'package:web/web.dart' as web;

/// Web：通过 data URL + 临时链接触发浏览器下载。
Future<String?> saveFile(
  String filename,
  List<int> bytes, {
  String mimeType = 'application/octet-stream',
}) async {
  final url = 'data:$mimeType;base64,${base64Encode(bytes)}';
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  return null;
}
