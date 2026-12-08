import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/status_badge.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../../widgets/molecules/section_header.dart';
import '../household_controller.dart';
import '../household_labels.dart';
import '../models/household.dart';

/// Household Management (UI-08A), opened by Manage Household on Home.
///
/// Household members only: the router sends personal users back to Home.
/// For now it lists the members and their role; the Admin and Member
/// actions (invite, remove, transfer, delete, leave) come next.
class HouseholdManagementScreen extends StatelessWidget {
  const HouseholdManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HouseholdController>();
    final household = controller.household;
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
            const BackLink(label: 'Back to Home'),
            const SizedBox(height: MiseSpacing.sm),
            Semantics(
              header: true,
              child: Text(household?.name ?? 'Household', style: MiseText.h1),
            ),
            if (household != null)
              Text(
                memberCountLabel(household.memberCount),
                style: MiseText.bodySmall.copyWith(color: MiseColors.textMuted),
              ),
            const SizedBox(height: MiseSpacing.lg),
            if (controller.loadError != null)
              ErrorBanner(message: controller.loadError!)
            else if (household == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              const SectionHeader('Members'),
              for (final member in household.members) ...[
                _MemberRow(
                  member: member,
                  isMe: member.user.id == controller.me.id,
                ),
                const SizedBox(height: MiseSpacing.sm),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Avatar, name, @username and the Admin/Member label.
class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.isMe});

  final HouseholdMember member;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final user = member.user;
    return MiseCard(
      child: Row(
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              backgroundColor: MiseColors.secondary,
              foregroundColor: MiseColors.primary,
              child: Text(user.initial),
            ),
          ),
          const SizedBox(width: MiseSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${user.fullName} (You)' : user.fullName,
                  style: MiseText.h3,
                ),
                Text('@${user.username}', style: MiseText.caption),
              ],
            ),
          ),
          StatusBadge(
            label: roleLabel(member.role),
            tone: member.isAdmin ? BadgeTone.positive : BadgeTone.neutral,
          ),
        ],
      ),
    );
  }
}
