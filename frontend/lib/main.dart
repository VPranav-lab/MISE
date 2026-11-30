import 'package:material_ui/material_ui.dart';

import 'core/theme/mise_theme.dart';
import 'dev/theme_gallery_page.dart';

void main() {
  runApp(const MiseApp());
}

/// Root widget of the MISE app.
///
/// For now it opens the design-token gallery. The router with session
/// redirects (increment 5) will replace `home`.
class MiseApp extends StatelessWidget {
  const MiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MISE',
      debugShowCheckedModeBanner: false,
      theme: MiseTheme.light(),
      home: const ThemeGalleryPage(),
    );
  }
}
