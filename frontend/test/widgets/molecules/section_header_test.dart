import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/section_header.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows the title in uppercase as a header', (tester) async {
    await tester.pumpWidget(host(const SectionHeader('Pantry items')));

    expect(find.text('PANTRY ITEMS'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('PANTRY ITEMS')),
      matchesSemantics(label: 'PANTRY ITEMS', isHeader: true),
    );
  });
}
