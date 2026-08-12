import 'package:uuid/uuid.dart';

/// UUID 生成器：元素 / 图层唯一标识的统一入口。
class UuidGenerator {
  UuidGenerator._();

  static final Uuid _uuid = Uuid();

  /// 生成 v4 UUID。
  static String generate() => _uuid.v4();
}
