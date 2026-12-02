import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../../household/models/household.dart';
import '../../household/models/household_user.dart';

/// Admin "Assign buyer" overlay: lists the household members, Cancel and
/// Assign buyer. Returns the chosen member, or null when cancelled.
Future<HouseholdUser?> showAssignBuyerDialog(
  BuildContext context, {
  required String itemName,
  required List<HouseholdMember> members,
  required String meId,
  String? currentBuyerId,
}) => showDialog<HouseholdUser>(
  context: context,
  builder: (_) => _AssignBuyerDialog(
    itemName: itemName,
    members: members,
    meId: meId,
    currentBuyerId: currentBuyerId,
  ),
);

class _AssignBuyerDialog extends StatefulWidget {
  const _AssignBuyerDialog({
    required this.itemName,
    required this.members,
    required this.meId,
    this.currentBuyerId,
  });

  final String itemName;
  final List<HouseholdMember> members;
  final String meId;
  final String? currentBuyerId;

  @override
  State<_AssignBuyerDialog> createState() => _AssignBuyerDialogState();
}

class _AssignBuyerDialogState extends State<_AssignBuyerDialog> {
  late String? _selected = widget.currentBuyerId;

  String _label(HouseholdMember member) {
    final name = member.user.id == widget.meId ? 'You' : member.user.firstName;
    return '$name - ${member.isAdmin ? 'Admin' : 'Household member'}';
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.members
        .where((m) => m.user.id == _selected)
        .firstOrNull;
    return MiseDialog(
      title: 'Assign buyer',
      actions: [
        MiseButton(
          label: 'Cancel',
          variant: MiseButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        MiseButton(
          label: 'Assign buyer',
          onPressed: chosen == null
              ? null
              : () => Navigator.of(context).pop(chosen.user),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose who will buy ${widget.itemName}.',
            style: MiseText.bodySmall,
          ),
          // RadioGroup holds the selected value for every radio below it.
          RadioGroup<String>(
            groupValue: _selected,
            onChanged: (id) => setState(() => _selected = id),
            child: Column(
              children: [
                for (final member in widget.members)
                  RadioListTile<String>(
                    value: member.user.id,
                    contentPadding: EdgeInsets.zero,
                    activeColor: MiseColors.primary,
                    title: Text(_label(member), style: MiseText.body),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
