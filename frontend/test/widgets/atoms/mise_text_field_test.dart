import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/widgets/atoms/mise_text_field.dart';

import '../../helpers/host.dart';

void main() {
  group('MiseTextField', () {
    testWidgets('marks required fields with an asterisk', (tester) async {
      await tester.pumpWidget(
        host(const MiseTextField(label: 'Food name', isRequired: true)),
      );
      expect(find.text('Food name *'), findsOneWidget);
    });

    testWidgets('shows an external error message', (tester) async {
      await tester.pumpWidget(
        host(const MiseTextField(label: 'Email', errorText: 'Invalid email')),
      );
      expect(find.text('Invalid email'), findsOneWidget);
    });

    testWidgets('password toggle reveals the text', (tester) async {
      await tester.pumpWidget(
        host(const MiseTextField(label: 'Password', obscure: true)),
      );
      TextField field() => tester.widget<TextField>(find.byType(TextField));

      expect(field().obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(field().obscureText, isFalse);
    });
  });
}
