
import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw/wenz_draw.dart';

void main() {
  group('PathSimplifier', () {
    test('保留首尾点', () {
      final points = [for (var i = 0; i < 100; i++) Offset(i.toDouble(), 0)];
      final simplified = PathSimplifier.simplify(points, 2.0);
      expect(simplified.first, points.first);
      expect(simplified.last, points.last);
    });

    test('共线点被大幅简化', () {
      final points = [for (var i = 0; i < 1000; i++) Offset(i.toDouble(), 0)];
      final simplified = PathSimplifier.simplify(points, 1.0);
      expect(simplified.length, 2);
    });

    test('拐点被保留', () {
      final points = <Offset>[
        const Offset(0, 0),
        const Offset(100, 0),
        const Offset(100, 100),
        const Offset(0, 100),
      ];
      final simplified = PathSimplifier.simplify(points, 0.5);
      expect(simplified, hasLength(4));
    });

    test('simplifyPathPoints 保留压感信息', () {
      final points = [
        for (var i = 0; i < 500; i++)
          PathPoint(position: Offset(i.toDouble(), 0), pressure: i.isEven ? 1.0 : 0.2),
      ];
      final simplified = PathSimplifier.simplifyPathPoints(points, 1.0);
      expect(simplified.length, lessThan(10));
      expect(simplified.first.pressure, points.first.pressure);
      expect(simplified.last.pressure, points.last.pressure);
    });

    test('点到线段垂直距离', () {
      const a = Offset(0, 0);
      const b = Offset(10, 0);
      expect(
        PathSimplifier.perpendicularDistance(const Offset(5, 3), a, b),
        closeTo(3, 1e-9),
      );
      expect(
        PathSimplifier.perpendicularDistance(const Offset(15, 0), a, b),
        closeTo(5, 1e-9), // 垂足落在延长线上时取端点距离
      );
    });
  });
}
