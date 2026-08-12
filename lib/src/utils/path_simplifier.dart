import 'dart:ui';

/// Ramer–Douglas–Peucker (RDP) 路径简化算法。
///
/// 将高采样率手绘轨迹（约 1000 点）简化为 100~200 点，
/// 在保留形状特征的前提下降低渲染与存储成本。
class PathSimplifier {
  PathSimplifier._();

  /// 简化点列：保留首尾点，剔除与折线偏差小于 [epsilon] 的点。
  static List<Offset> simplify(List<Offset> points, double epsilon) {
    if (points.length <= 2 || epsilon <= 0) {
      return List<Offset>.from(points);
    }
    final kept = <int>{};
    _simplifyIndices(points, 0, points.length - 1, epsilon, kept);
    final indices = kept.toList()..sort();
    return [for (final i in indices) points[i]];
  }

  /// 简化路径点（保留压感等附加信息）：按位置做 RDP，
  /// 保留被保留点的原始数据。
  static List<T> simplifyPathPoints<T extends PathPointLike>(
    List<T> points,
    double epsilon,
  ) {
    if (points.length <= 2 || epsilon <= 0) {
      return List<T>.from(points);
    }
    final positions = [for (final p in points) p.position];
    final kept = <int>{};
    _simplifyIndices(positions, 0, positions.length - 1, epsilon, kept);
    final indices = kept.toList()..sort();
    return [for (final i in indices) points[i]];
  }

  /// 点到线段的垂直距离。
  static double perpendicularDistance(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lengthSquared == 0) {
      return (point - a).distance;
    }
    final t =
        (((point.dx - a.dx) * ab.dx + (point.dy - a.dy) * ab.dy) /
                lengthSquared)
            .clamp(0.0, 1.0);
    final projection = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (point - projection).distance;
  }

  static void _simplifyIndices(
    List<Offset> points,
    int first,
    int last,
    double epsilon,
    Set<int> kept,
  ) {
    kept.add(first);
    kept.add(last);
    if (last <= first + 1) {
      return;
    }
    var maxDistance = 0.0;
    var maxIndex = first;
    for (var i = first + 1; i < last; i++) {
      final d = perpendicularDistance(points[i], points[first], points[last]);
      if (d > maxDistance) {
        maxDistance = d;
        maxIndex = i;
      }
    }
    if (maxDistance > epsilon) {
      _simplifyIndices(points, first, maxIndex, epsilon, kept);
      _simplifyIndices(points, maxIndex, last, epsilon, kept);
    }
  }
}

/// 简化算法的输入抽象：位置 + 可携带额外数据（如压感）。
///
/// 通常由 [PathPointLike] 的实现类（如 PathPoint）提供。
abstract interface class PathPointLike {
  Offset get position;
}
