import 'package:material_ui/material_ui.dart';
import 'package:mise/core/theme/mise_theme.dart';

/// Wraps a widget in a themed app so it can be pumped alone in a test.
Widget host(Widget child) => MaterialApp(
  theme: MiseTheme.light(),
  home: Scaffold(body: Center(child: child)),
);
