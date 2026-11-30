import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/mise_colors.dart';
import '../../core/theme/mise_icons.dart';
import '../../core/theme/mise_spacing.dart';
import '../../core/theme/mise_text.dart';

/// Labelled text input (D2 Atoms sheet: 48 px high, 8 px radius).
///
/// States: default (grey border), focused (green, 2 px), filled (dark
/// border), error (red, 2 px, message below) and disabled (grey fill).
/// It is a [TextFormField], so it works inside a [Form] with [validator].
class MiseTextField extends StatefulWidget {
  const MiseTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.isRequired = false,
    this.enabled = true,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;

  /// Small muted line between the label and the field
  /// ("Read the date printed on the package").
  final String? helper;

  /// Error coming from outside the form, e.g. from the server.
  final String? errorText;

  /// Adds " *" after the label.
  final bool isRequired;
  final bool enabled;

  /// Password field: hides the text and shows a show/hide toggle.
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// For fields that open a picker instead of the keyboard (expiry date).
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffixIcon;

  @override
  State<MiseTextField> createState() => _MiseTextFieldState();
}

class _MiseTextFieldState extends State<MiseTextField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    // Rebuild when the text changes, to switch between "default" and
    // "filled" border colours.
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    // Only dispose the controller if we created it ourselves.
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = _controller.text.isNotEmpty;
    const radius = MiseRadius.smAll;

    Widget? suffix = widget.suffixIcon;
    if (widget.obscure) {
      suffix = IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(
          _hidden ? MiseIcons.visibility : MiseIcons.visibilityOff,
          color: MiseColors.textMuted,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.isRequired ? '${widget.label} *' : widget.label,
          style: MiseText.bodySmall,
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 2),
          Text(widget.helper!, style: MiseText.caption),
        ],
        const SizedBox(height: MiseSpacing.sm),
        TextFormField(
          controller: _controller,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          onTap: widget.onTap,
          obscureText: _hidden,
          enableSuggestions: !widget.obscure,
          autocorrect: !widget.obscure,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          inputFormatters: widget.inputFormatters,
          autofillHints: widget.autofillHints,
          validator: widget.validator,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onSubmitted,
          style: MiseText.body.copyWith(
            color: widget.enabled
                ? MiseColors.textPrimary
                : MiseColors.disabledText,
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            errorText: widget.errorText,
            errorMaxLines: 3,
            suffixIcon: suffix,
            fillColor: widget.enabled
                ? MiseColors.surface
                : MiseColors.disabledField,
            // The other borders (focused, error, disabled) come from the theme.
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(
                color: filled ? MiseColors.textPrimary : MiseColors.placeholder,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
