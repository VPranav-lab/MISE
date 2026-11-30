import 'package:flutter_test/flutter_test.dart';
import 'package:mise/main.dart';

void main() {
  testWidgets('MiseApp starts and shows the placeholder', (tester) async {
    await tester.pumpWidget(const MiseApp());

    expect(find.text('MISE'), findsOneWidget);
  });
}
