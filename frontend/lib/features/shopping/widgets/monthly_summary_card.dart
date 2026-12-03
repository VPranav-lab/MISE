import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../shopping_controller.dart';

/// Summary of one month's plan (UI-07): "3 planned items" and
/// "1 needs a buyer · 1 essential left · 1 bought".
///
/// The counts come from [ShoppingController.summaryFor], computed from the
/// real items, never stored separately.
class MonthlySummaryCard extends StatelessWidget {
  const MonthlySummaryCard({
    super.key,
    required this.summary,
    required this.personal,
  });

  final MonthSummary summary;

  /// Personal Use has no buyers: "2 to buy" instead of "needs a buyer".
  final bool personal;

  /// "1 planned item", "3 planned items".
  static String plannedLabel(int n) =>
      '$n planned ${n == 1 ? 'item' : 'items'}';

  static String detailsLabel(MonthSummary s, {required bool personal}) => [
    if (personal)
      '${s.remaining} to buy'
    else
      '${s.unassigned} ${s.unassigned == 1 ? 'needs' : 'need'} a buyer',
    '${s.essentialsLeft} essential left',
    '${s.bought} bought',
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(plannedLabel(summary.planned), style: MiseText.h3),
          const SizedBox(height: 2),
          Text(
            summary.planned == 0
                ? 'Nothing planned for this month yet.'
                : detailsLabel(summary, personal: personal),
            style: MiseText.caption,
          ),
        ],
      ),
    );
  }
}
