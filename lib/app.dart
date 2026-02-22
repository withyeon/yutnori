import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'core/routes.dart';
import 'providers/auth_provider.dart';
import 'providers/lobby_provider.dart';
import 'providers/room_provider.dart';
import 'providers/game_provider.dart';
import 'features/auth/auth_screen.dart';
import 'features/lobby/lobby_screen.dart';
import 'features/room/room_waiting_screen.dart';
import 'features/game/game_screen.dart';

/// 앱 루트: 테마, Provider, 라우팅
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '윷놀이',
      theme: AppTheme.theme,
      initialRoute: AppRoutes.auth,
      routes: {
        AppRoutes.auth: (_) => const AuthScreen(),
        AppRoutes.lobby: (_) => const LobbyScreen(),
        AppRoutes.room: (context) {
          final roomId = ModalRoute.of(context)!.settings.arguments as String?;
          if (roomId == null) return const Scaffold(body: Center(child: Text('방 정보 없음')));
          return RoomWaitingScreen(roomId: roomId);
        },
        AppRoutes.game: (context) {
          final roomId = ModalRoute.of(context)!.settings.arguments as String?;
          if (roomId == null) return const Scaffold(body: Center(child: Text('게임 정보 없음')));
          return GameScreen(roomId: roomId);
        },
      },
    );
  }
}
