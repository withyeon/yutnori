import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../widgets/wood_card.dart';
import '../../online/backend.dart';
import '../online/online_lobby_screen.dart';
import '../setup/setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.backend});

  /// 온라인 서버. 연결돼 있지 않으면 null이고 온라인 방은 막아 둔다.
  final GameBackend? backend;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Text(
                  '윷놀이',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.accentDeep,
                  ),
                ),
                const SizedBox(height: 32),
                _ModeCard(
                  title: '한 기기에서 같이 하기',
                  subtitle: '2~4팀이 돌려 가며 던집니다',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SetupScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _ModeCard(
                  title: 'AI와 대전',
                  subtitle: '쉬움·보통·어려움, AI 1~3명',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SetupScreen(vsAi: true),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _ModeCard(
                  title: '온라인 친구 방',
                  subtitle: backend == null ? '준비 중' : '방 코드로 친구를 초대합니다',
                  onTap: backend == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                OnlineLobbyScreen(backend: backend!),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.title, required this.subtitle, this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: WoodCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
