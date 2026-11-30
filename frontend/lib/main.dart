import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_dependencies.dart';
import 'core/theme/mise_theme.dart';
import 'dev/theme_gallery_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final dependencies = AppDependencies.production();
  // Check the stored session in the background while the first frame shows.
  dependencies.session.restore();
  runApp(MiseApp(dependencies: dependencies));
}

/// Root widget of the MISE app.
///
/// For now it opens the design-token gallery. The router with session
/// redirects (increment 6) will replace `home`.
class MiseApp extends StatelessWidget {
  const MiseApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: dependencies.providers,
      child: MaterialApp(
        title: 'MISE',
        debugShowCheckedModeBanner: false,
        theme: MiseTheme.light(),
        home: const ThemeGalleryPage(),
      ),
    );
  }
}
