import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../models/plan_month.dart';
import '../models/shopping_item.dart';
import '../shopping_controller.dart';
import '../widgets/month_selector.dart';
import '../widgets/monthly_summary_card.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/shopping_sections.dart';
import 'shopping_item_form_screen.dart';

/// UI-07 Monthly Shopping Plan: month selector, summary, add field and the
/// same three sections as Quick Shopping, for the selected month only.
///
/// A secondary page (no bottom bar), opened from the List tab's selector
/// or from Home's "Open plan" with [initialMonth].
class MonthlyPlanScreen extends StatefulWidget {
  const MonthlyPlanScreen({super.key, this.initialMonth});

  /// Null opens the current month.
  final PlanMonth? initialMonth;

  @override
  State<MonthlyPlanScreen> createState() => _MonthlyPlanScreenState();
}

class _MonthlyPlanScreenState extends State<MonthlyPlanScreen> {
  // `late` + initializer: computed once, on first use, when `context` is
  // ready (the controller is read from the widget tree).
  late PlanMonth _month =
      widget.initialMonth ?? context.read<ShoppingController>().currentMonth;
  String? _banner;

  void _showBanner(String message) {
    if (mounted) setState(() => _banner = message);
  }

  /// The month is only UI state: every month's items are already loaded,
  /// so changing it just filters them again (nothing to fetch).
  void _changeMonth(PlanMonth month) => setState(() {
    _month = month;
    _banner = null;
  });

  Future<void> _openForm(String name) async {
    final message = await context.push<String>(
      AppRoutes.shoppingItem,
      extra: ShoppingItemFormArgs(
        initialName: name,
        list: ShoppingListType.monthly,
        month: _month,
      ),
    );
    if (message != null) _showBanner(message);
  }

  @override
  Widget build(BuildContext context) {
    final shopping = context.watch<ShoppingController>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
          ),
          children: [
            const BackLink(label: 'Back to Shopping List'),
            const SizedBox(height: MiseSpacing.sm),
            Semantics(
              header: true,
              child: const Text('Monthly Shopping Plan', style: MiseText.h1),
            ),
            const SizedBox(height: MiseSpacing.lg),
            MonthSelector(month: _month, onChanged: _changeMonth),
            const SizedBox(height: MiseSpacing.sm),
            MonthlySummaryCard(
              summary: shopping.summaryFor(_month),
              personal: shopping.isPersonal,
            ),
            const SizedBox(height: MiseSpacing.lg),
            QuickAddBar(hint: 'Add monthly item...', onAdd: _openForm),
            if (_banner != null) ...[
              const SizedBox(height: MiseSpacing.sm),
              SuccessBanner(message: _banner!),
            ],
            const SizedBox(height: MiseSpacing.sm),
            ShoppingSectionsView(
              list: ShoppingListType.monthly,
              month: _month,
              onMessage: _showBanner,
            ),
          ],
        ),
      ),
    );
  }
}
