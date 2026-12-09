import 'dart:async';
import 'dart:math';

import 'package:yut_engine/yut_engine.dart';

import 'backend.dart';

/// 메모리에서 도는 서버. 테스트에서 여러 기기를 한 프로세스로 흉내 낸다.
///
/// 실제 서버가 지켜야 할 규칙(차례 확인, 버전 확인, 서버가 정하는 윷 결과,
/// 서버 시계 기준 시간 초과)을 그대로 구현해 둔 기준 구현이기도 하다.
class MemoryServer {
  MemoryServer({Random? random, DateTime Function()? now})
    : _random = random ?? Random(),
      _now = now ?? DateTime.now;

  final Random _random;
  final DateTime Function() _now;
  final _rooms = <String, Room>{};
  final _games = <String, OnlineGame>{};
  final _roomEvents = StreamController<String>.broadcast(sync: true);
  final _gameEvents = StreamController<String>.broadcast(sync: true);
  var _nextUid = 0;

  /// 새 기기 하나의 접속.
  MemoryBackend connect() => MemoryBackend._(this, 'user${++_nextUid}');

  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _newCode() {
    while (true) {
      final code = [
        for (var i = 0; i < 6; i++)
          _codeChars[_random.nextInt(_codeChars.length)],
      ].join();
      if (!_rooms.containsKey(code)) return code;
    }
  }

  Room _room(String code) {
    final room = _rooms[code.toUpperCase()];
    if (room == null) throw const BackendException('방을 찾을 수 없습니다');
    return room;
  }

  void _saveRoom(Room room) {
    _rooms[room.code] = room;
    _roomEvents.add(room.code);
  }

  void _saveGame(
    String code,
    GameState state,
    GameAction? action,
    int version,
  ) {
    final seconds = state.rules.turnSeconds;
    _games[code] = OnlineGame(
      version: version,
      state: state,
      lastAction: action,
      deadline: seconds > 0 && state.phase != Phase.finished
          ? _now().add(Duration(seconds: seconds))
          : null,
    );
    _gameEvents.add(code);
  }

  /// [uid]가 지금 차례인 판을 돌려준다. 아니면 거절한다.
  OnlineGame _turnOf(String code, String uid, int version) {
    final room = _room(code);
    final game = _games[room.code];
    if (game == null) throw const BackendException('아직 시작하지 않은 방입니다');
    if (game.version != version) throw const BackendException('이미 진행된 차례입니다');
    if (room.seatOf(uid) != game.state.seat) {
      throw const BackendException('내 차례가 아닙니다');
    }
    return game;
  }

  void _apply(String code, OnlineGame game, GameAction action) {
    final GameState next;
    try {
      next = apply(game.state, action).state;
    } on IllegalActionError catch (e) {
      throw BackendException(e.message);
    }
    _saveGame(code, next, action, game.version + 1);
  }

  Stream<T?> _watch<T>(String code, Stream<String> events, T? Function() read) {
    return Stream<T?>.multi((listener) {
      listener.add(read());
      final sub = events
          .where((c) => c == code)
          .listen((_) => listener.add(read()));
      listener.onCancel = sub.cancel;
    });
  }
}

/// [MemoryServer]에 접속한 기기 하나.
class MemoryBackend implements GameBackend {
  MemoryBackend._(this._server, this.uid);

  final MemoryServer _server;

  @override
  final String uid;

  @override
  Future<Room> createRoom({
    required String name,
    required RuleSet rules,
    required int maxPlayers,
    required bool teamMode,
  }) async {
    if (maxPlayers < 2 || maxPlayers > 4) {
      throw const BackendException('정원은 2~4명입니다');
    }
    if (teamMode && maxPlayers != 4) {
      throw const BackendException('팀전은 4명이어야 합니다');
    }
    final room = Room(
      code: _server._newCode(),
      hostUid: uid,
      rules: rules,
      maxPlayers: maxPlayers,
      teamMode: teamMode,
      players: [RoomPlayer(uid: uid, name: name)],
      started: false,
    );
    _server._saveRoom(room);
    return room;
  }

  @override
  Future<Room> joinRoom(String code, String name) async {
    final room = _server._room(code);
    if (room.seatOf(uid) >= 0) return room;
    if (room.started) throw const BackendException('이미 시작한 방입니다');
    if (room.players.length >= room.maxPlayers) {
      throw const BackendException('방이 가득 찼습니다');
    }
    final joined = room.copyWith(
      players: [
        ...room.players,
        RoomPlayer(uid: uid, name: name),
      ],
    );
    _server._saveRoom(joined);
    return joined;
  }

  @override
  Future<void> leaveRoom(String code) async {
    final room = _server._rooms[code.toUpperCase()];
    if (room == null || room.started || room.seatOf(uid) < 0) return;
    final rest = [
      for (final p in room.players)
        if (p.uid != uid) p,
    ];
    if (rest.isEmpty) {
      _server._rooms.remove(room.code);
      _server._roomEvents.add(room.code);
      return;
    }
    _server._saveRoom(
      room.copyWith(
        players: rest,
        hostUid: room.hostUid == uid ? rest.first.uid : null,
      ),
    );
  }

  @override
  Stream<Room?> watchRoom(String code) {
    final key = code.toUpperCase();
    return _server._watch(
      key,
      _server._roomEvents.stream,
      () => _server._rooms[key],
    );
  }

  @override
  Future<void> startGame(String code) async {
    final room = _server._room(code);
    if (room.hostUid != uid) throw const BackendException('방장만 시작할 수 있습니다');
    if (room.started) return;
    if (!room.canStart) {
      throw BackendException(
        room.teamMode ? '팀전은 4명이 모여야 시작합니다' : '2명 이상이어야 시작합니다',
      );
    }
    _server._saveGame(
      room.code,
      GameState.initial(rules: room.rules, seatTeams: room.seatTeams),
      null,
      0,
    );
    _server._saveRoom(room.copyWith(started: true));
  }

  @override
  Stream<OnlineGame?> watchGame(String code) {
    final key = code.toUpperCase();
    return _server._watch(
      key,
      _server._gameEvents.stream,
      () => _server._games[key],
    );
  }

  @override
  Future<void> throwYut(String code, int version) async {
    final game = _server._turnOf(code, uid, version);
    final outcome = YutThrower(game.state.rules, _server._random).throwSticks();
    _server._apply(code.toUpperCase(), game, ThrowAction(outcome));
  }

  @override
  Future<void> move(String code, int version, MoveAction action) async {
    final game = _server._turnOf(code, uid, version);
    _server._apply(code.toUpperCase(), game, action);
  }

  @override
  Future<void> claimTimeout(String code, int version) async {
    final room = _server._room(code);
    if (room.seatOf(uid) < 0) throw const BackendException('이 방의 참가자가 아닙니다');
    final game = _server._games[room.code];
    if (game == null ||
        game.version != version ||
        game.state.phase == Phase.finished) {
      return;
    }
    final deadline = game.deadline;
    if (deadline == null || _server._now().isBefore(deadline)) return;
    final state = game.state;
    final GameAction action = state.phase == Phase.throwing
        ? ThrowAction(YutThrower(state.rules, _server._random).throwSticks())
        : chooseMove(state, AiLevel.normal, random: _server._random);
    _server._apply(room.code, game, action);
  }
}
