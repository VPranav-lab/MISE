import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/error_banner.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows the message as a live region', (tester) async {
    await tester.pumpWidget(host(const ErrorBanner(message: 'Wrong code')));
    expect(find.text('Wrong code'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(ErrorBanner)),
      matchesSemantics(label: 'Wrong code', isLiveRegion: true),
    );
  });
}
