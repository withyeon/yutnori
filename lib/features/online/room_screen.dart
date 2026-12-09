import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../online/backend.dart';
import '../../online/online_game_controller.dart';
import '../game/game_screen.dart';

/// 시작 전 대기실. 방 코드를 보여 주고, 방장이 시작하면 게임으로 넘어간다.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.backend, required this.initial});
  final GameBackend backend;
  final Room initial;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  late Room _room = widget.initial;
  late final StreamSubscription<Room?> _subscription;
  StreamSubscription<OnlineGame?>? _gameSubscription;
  bool _entered = false;
  bool _left = false;

  GameBackend get _backend => widget.backend;

  @override
  void initState() {
    super.initState();
    _subscription = _backend.watchRoom(_room.code).listen(_onRoom);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _gameSubscription?.cancel();
    super.dispose();
  }

  void _onRoom(Room? room) {
    if (!mounted || _left) return;
    if (room == null) {
      _left = true;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('방이 없어졌습니다')));
      Navigator.of(context).pop();
      return;
    }
    setState(() => _room = room);
    if (room.started) _enterGame(room);
  }

  /// 게임이 시작되면 첫 상태가 올 때까지 기다렸다가 게임 화면으로 넘어간다.
  void _enterGame(Room room) {
    if (_gameSubscription != null) return;
    _gameSubscription = _backend.watchGame(room.code).listen((game) {
      if (game == null || _entered || !mounted) return;
      _entered = true;
      _gameSubscription?.cancel();
      _openGame(room, game);
    });
  }

  void _openGame(Room room, OnlineGame game) {
    final teams = [
      for (var t = 0; t < (room.teamMode ? 2 : room.players.length); t++)
        TeamInfo(
          room.teamMode ? AppTheme.teamNames[t] : room.players[t].name,
          AppTheme.teamColors[t],
        ),
    ];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          canRestart: false,
          create: () => OnlineGameController(
            backend: _backend,
            room: room,
            initial: game,
            teams: teams,
          ),
        ),
      ),
    );
  }

  Future<void> _start() async {
    try {
      await _backend.startGame(_room.code);
    } on BackendException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _leave() async {
    _left = true;
    await _backend.leaveRoom(_room.code);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final isHost = room.hostUid == _backend.uid;
    final seatTeams = room.seatTeams;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('대기실'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: '방에서 나가기',
            onPressed: _leave,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    '방 코드',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SelectableText(
                        room.code,
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                          color: AppTheme.accentDeep,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy),
                        tooltip: '코드 복사',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: room.code),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('코드를 복사했습니다')),
                          );
                        },
                      ),
                    ],
                  ),
                  const Text(
                    '친구에게 이 코드를 알려 주세요',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '참가자 ${room.players.length}/${room.maxPlayers}'
                    '${room.teamMode ? ' · 2대2 팀전' : ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < room.maxPlayers; i++)
                    _PlayerRow(
                      player: i < room.players.length ? room.players[i] : null,
                      color: AppTheme.teamColors[room.teamMode ? i % 2 : i],
                      teamName: room.teamMode
                          ? AppTheme.teamNames[i % 2]
                          : null,
                      isHost:
                          i < room.players.length &&
                          room.players[i].uid == room.hostUid,
                      isMe:
                          i < room.players.length &&
                          room.players[i].uid == _backend.uid,
                      turnOrder: i < seatTeams.length ? i + 1 : null,
                    ),
                  const SizedBox(height: 24),
                  if (isHost)
                    ElevatedButton(
                      onPressed: room.canStart && !room.started ? _start : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('시작', style: TextStyle(fontSize: 18)),
                      ),
                    )
                  else
                    const Text(
                      '방장이 시작하기를 기다리는 중입니다',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  if (isHost && !room.canStart)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        room.teamMode
                            ? '4명이 모이면 시작할 수 있습니다'
                            : '2명 이상 모이면 시작할 수 있습니다',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.color,
    required this.teamName,
    required this.isHost,
    required this.isMe,
    required this.turnOrder,
  });

  /// 아직 빈자리면 null.
  final RoomPlayer? player;
  final Color color;
  final String? teamName;
  final bool isHost;
  final bool isMe;
  final int? turnOrder;

  @override
  Widget build(BuildContext context) {
    final p = player;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p == null ? Colors.transparent : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.woodMedium.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p == null ? Colors.transparent : color,
              border: Border.all(color: color, width: 2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              p == null ? '빈자리' : '${p.name}${isMe ? ' (나)' : ''}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: p == null ? FontWeight.w400 : FontWeight.w700,
                color: p == null
                    ? AppTheme.textSecondary
                    : AppTheme.textPrimary,
              ),
            ),
          ),
          if (teamName != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                teamName!,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          if (isHost)
            const Text('방장', style: TextStyle(color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}
