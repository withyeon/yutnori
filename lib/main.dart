import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'online/backend.dart';
import 'online/connect.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(YutnoriApp(backend: await connectOnline()));
}

class YutnoriApp extends StatelessWidget {
  const YutnoriApp({super.key, this.backend});

  /// 온라인 서버. 서버 설정이 없으면 null이고 온라인 메뉴가 막힌다.
  final GameBackend? backend;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '윷놀이',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: HomeScreen(backend: backend),
    );
  }
}
