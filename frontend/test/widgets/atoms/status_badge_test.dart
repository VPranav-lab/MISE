import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/widgets/atoms/status_badge.dart';

import '../../helpers/host.dart';

void main() {
  group('StatusBadge', () {
    testWidgets('named constructors show the D2 labels', (tester) async {
      await tester.pumpWidget(
        host(
          const Column(
            children: [
              StatusBadge.lowStock(),
              StatusBadge.expiringSoon(),
              StatusBadge.missing(),
            ],
          ),
        ),
      );
      expect(find.text('Low Stock'), findsOneWidget);
      expect(find.text('Expiring soon'), findsOneWidget);
      expect(find.text('Missing'), findsOneWidget);
    });
  });
}
