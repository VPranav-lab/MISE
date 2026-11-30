import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MiseApp());
}

/// Root widget of the MISE app.
///
/// For now it only shows a placeholder screen. The MISE theme (increment 2)
/// and the router with session redirects (increment 5) will be plugged in here.
class MiseApp extends StatelessWidget {
  const MiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MISE',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Inter'),
      home: const Scaffold(
        body: Center(child: Text('MISE')),
      ),
    );
  }
}
