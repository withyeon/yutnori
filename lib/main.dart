import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/lobby_provider.dart';
import 'providers/room_provider.dart';
import 'providers/game_provider.dart';

/// 앱 진입점
/// 1. Firebase 초기화
/// 2. Provider 등록
/// 3. 익명 로그인 후 로비로 이동 (AuthScreen에서 처리)
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..ensureLogin()),
        ChangeNotifierProvider(create: (_) => LobbyProvider()),
        ChangeNotifierProvider(create: (_) => RoomProvider()),
        ChangeNotifierProvider(create: (_) => GameProvider()),
      ],
      child: const App(),
    ),
  );
}
