import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/search_filter_bar.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('reports typed text and filter taps', (tester) async {
    String? query;
    var filterTaps = 0;
    await tester.pumpWidget(
      host(
        SearchFilterBar(
          hint: 'Search pantry...',
          onChanged: (v) => query = v,
          onFilterTap: () => filterTaps++,
        ),
      ),
    );

    expect(find.text('Search pantry...'), findsOneWidget);
    await tester.enterText(find.byType(SearchFilterBar), 'egg');
    expect(query, 'egg');
    await tester.tap(find.byTooltip('Filter'));
    expect(filterTaps, 1);
  });
}
