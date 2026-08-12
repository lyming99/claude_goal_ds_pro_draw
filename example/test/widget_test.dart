import 'package:flutter_test/flutter_test.dart';
import 'package:wenz_draw_example/main.dart';

void main() {
  testWidgets('示例应用启动渲染', (tester) async {
    await tester.pumpWidget(const WenzDrawExampleApp());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('图层'), findsOneWidget);
  });
}
