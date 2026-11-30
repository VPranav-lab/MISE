import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_dependencies.dart';
import 'core/theme/mise_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final dependencies = AppDependencies.production();
  // Check the stored session while the splash screen shows.
  dependencies.session.restore();
  runApp(MiseApp(dependencies: dependencies));
}

/// Root widget of the MISE app: shared services, theme and router.
class MiseApp extends StatelessWidget {
  const MiseApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: dependencies.providers,
      child: MaterialApp.router(
        title: 'MISE',
        debugShowCheckedModeBanner: false,
        theme: MiseTheme.light(),
        routerConfig: dependencies.router,
      ),
    );
  }
}
