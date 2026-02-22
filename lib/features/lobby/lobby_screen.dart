import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/routes.dart';
import '../../core/constants.dart';
import '../../data/models/room.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lobby_provider.dart';
import '../../widgets/wood_card.dart';

/// 로비: 방 목록 표시, 방 만들기, 방 입장
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  @override
  void initState() {
    super.initState();
    context.read<LobbyProvider>().subscribeRooms();
  }

  void _showCreateRoom(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final uid = auth.uid;
    if (uid == null) return;

    int maxPlayers = 4;
    String gameMode = 'individual';
    final titleController = TextEditingController(text: '윷놀이 방');

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.woodPale,
            title: const Text('방 만들기'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: '방 제목'),
                  ),
                  const SizedBox(height: 16),
                  Text('최대 인원 (${AppConstants.roomMinPlayers}~${AppConstants.roomMaxPlayers}명)', style: const TextStyle(color: AppTheme.textSecondary)),
                  Slider(
                    value: maxPlayers.toDouble(),
                    min: AppConstants.roomMinPlayers.toDouble(),
                    max: AppConstants.roomMaxPlayers.toDouble(),
                    divisions: AppConstants.roomMaxPlayers - AppConstants.roomMinPlayers,
                    onChanged: (v) {
                      maxPlayers = v.toInt();
                      setDialogState(() {});
                    },
                  ),
                  Text('$maxPlayers명', style: const TextStyle(color: AppTheme.textPrimary)),
                  if (maxPlayers == 4) ...[
                    const SizedBox(height: 8),
                    const Text('게임 모드', style: TextStyle(color: AppTheme.textSecondary)),
                    Row(
                      children: [
                        Radio<String>(
                          value: 'individual',
                          groupValue: gameMode,
                          onChanged: (v) {
                            gameMode = v!;
                            setDialogState(() {});
                          },
                        ),
                        const Text('개인전'),
                        Radio<String>(
                          value: 'team',
                          groupValue: gameMode,
                          onChanged: (v) {
                            gameMode = v!;
                            setDialogState(() {});
                          },
                        ),
                        const Text('팀전'),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final roomId = await context.read<LobbyProvider>().createRoom(
                    hostUid: uid,
                    title: titleController.text.isEmpty ? '윷놀이 방' : titleController.text,
                    maxPlayers: maxPlayers,
                    gameMode: gameMode,
                  );
                  if (roomId != null && ctx.mounted) {
                    Navigator.of(ctx).pushNamed(AppRoutes.room, arguments: roomId);
                  }
                },
                child: const Text('만들기'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.woodPale,
      appBar: AppBar(
        title: const Text('윷놀이 로비'),
      ),
      body: Consumer2<AuthProvider, LobbyProvider>(
        builder: (context, auth, lobby, _) {
          if (lobby.error != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => lobby.clearError());
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lobby.error!)));
          }
          return RefreshIndicator(
            onRefresh: () async => lobby.subscribeRooms(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                WoodCard(
                  onTap: () => _showCreateRoom(context),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_circle_outline, color: AppTheme.textOnDark, size: 28),
                      SizedBox(width: 12),
                      Text('방 만들기', style: TextStyle(color: AppTheme.textOnDark, fontSize: 18)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text('방 목록', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppTheme.textPrimary)),
                const SizedBox(height: 8),
                if (lobby.rooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: Text('생성된 방이 없습니다.', style: TextStyle(color: AppTheme.textSecondary))),
                  )
                else
                  ...lobby.rooms.map((RoomModel room) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: WoodCard(
                        onTap: room.isFull
                            ? null
                            : () async {
                                final uid = auth.uid;
                                if (uid == null) return;
                                final ok = await lobby.joinRoom(room.id, uid);
                                if (ok && context.mounted) {
                                  Navigator.of(context).pushNamed(AppRoutes.room, arguments: room.id);
                                }
                              },
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(room.title, style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
                                  Text(
                                    '${room.currentCount}/${room.maxPlayers}명 · ${room.gameMode == 'team' ? '팀전' : '개인전'}',
                                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            if (room.isFull)
                              const Text('만석', style: TextStyle(color: AppTheme.textSecondary))
                            else
                              const Icon(Icons.arrow_forward, color: AppTheme.textPrimary),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
