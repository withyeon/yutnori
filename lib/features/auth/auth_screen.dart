import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/routes.dart';
import '../../providers/auth_provider.dart';

/// 익명 로그인 화면
/// 앱 실행 시 Firebase 익명 로그인 후 로비로 이동
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.woodPale,
      body: SafeArea(
        child: Center(
          child: Consumer<AuthProvider>(
            builder: (context, auth, _) {
              if (auth.isLoading) {
                return const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.woodDark),
                    SizedBox(height: 24),
                    Text('로그인 중...', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
                  ],
                );
              }
              if (auth.error != null) {
                return Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(auth.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.accentDeep)),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => auth.ensureLogin(),
                        child: const Text('다시 시도'),
                      ),
                    ],
                  ),
                );
              }
              if (auth.isLoggedIn) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.lobby);
                });
                return const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.woodDark),
                    SizedBox(height: 24),
                    Text('로비로 이동 중...', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
                  ],
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }
}
