import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/success_banner.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows the message as a live region', (tester) async {
    await tester.pumpWidget(
      host(const SuccessBanner(message: 'Apple juice added to Pantry!')),
    );
    expect(find.text('Apple juice added to Pantry!'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(SuccessBanner)),
      matchesSemantics(
        label: 'Apple juice added to Pantry!',
        isLiveRegion: true,
      ),
    );
  });
}
