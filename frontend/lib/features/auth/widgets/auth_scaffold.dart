import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/back_link.dart';

/// Common layout of the authentication screens (AUTH-01 to 07).
///
/// No bottom bar before entering the app (handover p. 11). The content
/// scrolls, so forms stay usable when the keyboard is open or the text
/// size is large.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.backLabel,
    this.onBack,
  });

  final String title;
  final String? subtitle;

  /// "Back to Welcome"... No back link when null.
  final String? backLabel;
  final VoidCallback? onBack;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (backLabel != null) BackLink(label: backLabel!, onTap: onBack),
              const SizedBox(height: MiseSpacing.sm),
              Semantics(header: true, child: Text(title, style: MiseText.h1)),
              if (subtitle != null) ...[
                const SizedBox(height: MiseSpacing.xs),
                Text(subtitle!, style: MiseText.bodySmall),
              ],
              const SizedBox(height: MiseSpacing.xl),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
