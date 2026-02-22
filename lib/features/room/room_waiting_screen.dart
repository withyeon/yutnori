import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/routes.dart';
import '../../core/constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/room_provider.dart';
import '../../widgets/wood_card.dart';

/// 대기방: 캐릭터(말) 선택, 방장은 게임 시작 가능
/// 다른 유저가 선택한 캐릭터는 비활성화
class RoomWaitingScreen extends StatefulWidget {
  final String roomId;

  const RoomWaitingScreen({super.key, required this.roomId});

  @override
  State<RoomWaitingScreen> createState() => _RoomWaitingScreenState();
}

class _RoomWaitingScreenState extends State<RoomWaitingScreen> {
  static const List<Color> characterColors = [
    AppTheme.pieceBlue,
    AppTheme.pieceGreen,
    AppTheme.pieceAmber,
    AppTheme.pieceBrown,
  ];

  @override
  void initState() {
    super.initState();
    context.read<RoomProvider>().subscribeRoom(widget.roomId);
  }

  @override
  void dispose() {
    context.read<RoomProvider>().disposeSubscription();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final roomP = context.watch<RoomProvider>();
    final room = roomP.room;
    final uid = auth.uid;

    if (room == null) {
      return Scaffold(
        backgroundColor: AppTheme.woodPale,
        appBar: AppBar(title: const Text('대기방')),
        body: const Center(child: CircularProgressIndicator(color: AppTheme.woodDark)),
      );
    }

    final isHost = room.hostUid == uid;
    final mySelection = room.characterSelection[uid];

    return Scaffold(
      backgroundColor: AppTheme.woodPale,
      appBar: AppBar(
        title: Text(room.title),
        actions: [
          TextButton(
            onPressed: () async {
              if (uid == null) return;
              await roomP.leaveRoom(widget.roomId, uid);
              if (mounted) Navigator.of(context).popUntil((r) => r.settings.name == AppRoutes.lobby);
            },
            child: const Text('나가기'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          WoodCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('인원: ${room.currentCount}/${room.maxPlayers}', style: const TextStyle(color: AppTheme.textPrimary)),
                Text('모드: ${room.gameMode == 'team' ? '팀전' : '개인전'}', style: const TextStyle(color: AppTheme.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('캐릭터(말) 선택', style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: List.generate(4, (index) {
              final locked = roomP.isCharacterSelected(index) && room.characterSelection[uid] != index;
              final isSelected = mySelection == index;
              return WoodCard(
                onTap: locked
                    ? null
                    : () async {
                        if (uid == null) return;
                        await roomP.selectCharacter(widget.roomId, uid, index);
                      },
                child: Container(
                  decoration: BoxDecoration(
                    color: characterColors[index].withValues(alpha: isSelected ? 1.0 : 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: locked
                      ? const Icon(Icons.lock, color: AppTheme.textOnDark)
                      : Text(
                          '${index + 1}',
                          style: const TextStyle(color: AppTheme.textOnDark, fontSize: 18),
                        ),
                ),
              );
            }),
          ),
          const SizedBox(height: 24),
          if (roomP.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(roomP.error!, style: const TextStyle(color: AppTheme.accentDeep)),
            ),
          if (isHost)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: roomP.isStarting
                    ? null
                    : () async {
                        if (uid == null) return;
                        final ok = await roomP.startGame(widget.roomId, uid);
                        if (ok && mounted) {
                          Navigator.of(context).pushReplacementNamed(AppRoutes.game, arguments: widget.roomId);
                        }
                      },
                child: roomP.isStarting
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.textOnDark))
                    : const Text('게임 시작'),
              ),
            )
          else
            const Center(child: Text('방장이 게임을 시작할 때까지 기다려 주세요.', style: TextStyle(color: AppTheme.textSecondary))),
        ],
      ),
    );
  }
}
