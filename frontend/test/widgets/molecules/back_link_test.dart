import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/theme/mise_theme.dart';
import 'package:mise/widgets/molecules/back_link.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('calls onTap when given', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(BackLink(label: 'Back to Recipes', onTap: () => taps++)),
    );
    await tester.tap(find.text('Back to Recipes'));
    expect(taps, 1);
  });

  testWidgets('pops the current page by default', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MiseTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: BackLink(label: 'Back to Pantry list'),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Back to Pantry list'), findsOneWidget);

    await tester.tap(find.text('Back to Pantry list'));
    await tester.pumpAndSettle();
    expect(find.text('Back to Pantry list'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });
}
