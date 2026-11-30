import 'package:flutter_test/flutter_test.dart';
import 'package:mise/main.dart';

void main() {
  testWidgets('MiseApp starts on the design-token gallery', (tester) async {
    await tester.pumpWidget(const MiseApp());

    expect(find.text('Design tokens'), findsOneWidget);
  });
}
