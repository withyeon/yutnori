import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/home/home_screen.dart';

void main() {
  runApp(const YutnoriApp());
}

class YutnoriApp extends StatelessWidget {
  const YutnoriApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '윷놀이',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const HomeScreen(),
    );
  }
}
