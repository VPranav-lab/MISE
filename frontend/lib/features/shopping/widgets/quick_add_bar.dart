import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';

/// "Add an item to buy..." field and "+Add" button (UI-06, UI-07).
///
/// The typed name only prefills the details form, where quantity and unit
/// are confirmed before the item is created (handover p. 13).
class QuickAddBar extends StatefulWidget {
  const QuickAddBar({
    super.key,
    required this.onAdd,
    this.hint = 'Add an item to buy...',
  });

  /// Receives the trimmed name (possibly empty).
  final ValueChanged<String> onAdd;

  /// "Add monthly item..." on the Monthly Plan.
  final String hint;

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    _name.clear();
    FocusScope.of(context).unfocus();
    widget.onAdd(name);
  }

  @override
  Widget build(BuildContext context) {
    // Same look as Frontend A's search field (52 px, 12 px radius).
    const border = OutlineInputBorder(
      borderRadius: MiseRadius.mdAll,
      borderSide: BorderSide(color: MiseColors.controlStroke),
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'Item to buy',
            child: TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _submit(),
              style: MiseText.body,
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: MiseText.body.copyWith(color: MiseColors.textMuted),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: MiseSpacing.lg,
                  vertical: 14,
                ),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: const BorderSide(
                    color: MiseColors.primary,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: MiseSpacing.sm),
        MiseButton(label: '+Add', expand: false, onPressed: _submit),
      ],
    );
  }
}
