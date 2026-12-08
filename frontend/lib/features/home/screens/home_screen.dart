import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../household/widgets/household_provider.dart';
import '../../notifications/data/sms_settings_repository.dart';
import '../../notifications/sms_settings_controller.dart';
import '../../notifications/widgets/sms_settings_card.dart';
import '../../pantry/pantry_controller.dart';
import '../../shopping/shopping_controller.dart';
import '../home_overview.dart';
import '../widgets/home_cards.dart';
import '../widgets/household_home_cards.dart';

/// Root "Home" tab (UI-08): greeting, pantry overview, NEEDS ATTENTION,
/// next month's plan, SMS settings and the household card (or, for
/// personal users, the Personal Use card), with a settings gear at the top.
///
/// Every count is derived from the active workspace's controllers, so Home
/// updates as soon as the Pantry or the lists change.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // SMS settings belong to the user and are only used on Home, so Home
    // creates their controller itself.
    return ChangeNotifierProvider(
      create: (context) => SmsSettingsController(
        repository: context.read<SmsSettingsRepository>(),
        userId: context.read<SessionController>().account!.user.id,
      )..load(),
      // Household card or Personal Use card (members, invitations).
      child: const HouseholdProvider(child: _HomeView()),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  /// Opens the Pantry tab already filtered on what needs attention.
  void _viewPantry(BuildContext context, PantryFilter filter) {
    context.read<PantryController>().setFilter(filter);
    context.go(AppRoutes.pantry);
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<SessionController>().account!;
    final pantry = context.watch<PantryController>();
    final shopping = context.watch<ShoppingController>();
    final overview = pantryOverviewOf(pantry.allItems, pantry.now);
    final nextMonth = shopping.currentMonth.next;
    final plan = shopping.summaryFor(nextMonth);

    final pantryDetails = pantry.loadError != null
        ? pantry.loadError!
        : pantry.loading && pantry.allItems.isEmpty
        ? 'Loading your pantry...'
        : overviewDetails(overview);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: const Text('Home', style: MiseText.h1),
                      ),
                      Text(
                        '${greetingFor(pantry.now)} · ${account.user.firstName}',
                        style: MiseText.bodySmall.copyWith(
                          color: MiseColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                // D3: small gear, top right, in both modes.
                IconButton(
                  tooltip: 'Account settings',
                  color: MiseColors.primary,
                  icon: const Icon(MiseIcons.settings),
                  onPressed: () => context.push(AppRoutes.accountSettings),
                ),
              ],
            ),
            const SizedBox(height: MiseSpacing.lg),
            HomeActionCard(
              caption: account.workspace.isHousehold
                  ? 'Household overview'
                  : 'Pantry overview',
              title: pantryCountLabel(overview.total),
              details: [pantryDetails],
              actionLabel: 'View pantry',
              onAction: () => _viewPantry(context, PantryFilter.all),
            ),
            const SectionHeader('Needs attention'),
            if (overview.lowStock.isEmpty && overview.expiring.isEmpty)
              const MiseCard(
                child: Text(
                  'All good: nothing is running low or expiring soon.',
                  style: MiseText.bodySmall,
                ),
              ),
            if (overview.lowStock.isNotEmpty)
              AttentionCard(
                title: 'Low stock',
                message: lowStockSentence(overview.lowStock),
                onViewPantry: () => _viewPantry(context, PantryFilter.lowStock),
              ),
            if (overview.lowStock.isNotEmpty && overview.expiring.isNotEmpty)
              const SizedBox(height: MiseSpacing.sm),
            if (overview.expiring.isNotEmpty)
              AttentionCard(
                title: 'Expiring soon',
                message: expiringSentence(overview.expiring, pantry.now),
                onViewPantry: () =>
                    _viewPantry(context, PantryFilter.expiringSoon),
              ),
            const SectionHeader('Monthly shopping'),
            HomeActionCard(
              title: "Next month's plan",
              details: [
                '${nextMonth.label} · ${plannedCountLabel(plan.planned)}',
                if (plan.planned > 0)
                  stillToDoLabel(plan, personal: shopping.isPersonal),
              ],
              actionLabel: 'Open plan',
              onAction: () =>
                  context.push(AppRoutes.monthlyPlanOf(nextMonth.key)),
            ),
            const SectionHeader('Notification settings'),
            const SmsSettingsCard(),
            // Household card, or the Personal Use card in its place.
            if (account.workspace.household case final household?) ...[
              const SectionHeader('Household'),
              HouseholdSummaryCard(household: household),
            ] else
              const PersonalUseSection(),
          ],
        ),
      ),
    );
  }
}
