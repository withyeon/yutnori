import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:supabase/supabase.dart';
import 'package:yut_engine/yut_engine.dart';

import 'backend.dart';

/// 서버와 주고받는 통로. 테스트에서는 가짜로 바꿔 끼운다.
abstract class ServerLink {
  /// 서버 함수(supabase/migrations의 yut_*)를 부른다.
  /// 서버가 거절하면 [BackendException]을 던진다.
  Future<dynamic> call(String function, Map<String, dynamic> params);

  /// 방이나 판이 바뀔 때마다 신호가 온다. 내용은 담기지 않는다.
  Stream<void> changes(String code);
}

/// Supabase로 가는 통로.
class SupabaseLink implements ServerLink {
  SupabaseLink(this.client);

  final SupabaseClient client;

  @override
  Future<dynamic> call(String function, Map<String, dynamic> params) async {
    try {
      return await client.rpc(function, params: params);
    } on PostgrestException catch (e) {
      // 서버 함수가 직접 거절한 경우(P0001)에만 그 문구를 보여 준다.
      throw BackendException(e.code == 'P0001' ? e.message : '서버 요청에 실패했습니다');
    } catch (_) {
      throw const BackendException('서버에 연결하지 못했습니다');
    }
  }

  @override
  Stream<void> changes(String code) {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    controller = StreamController<void>(
      onListen: () {
        channel = client
            .channel('yut:$code')
            .onBroadcast(
              event: 'changed',
              callback: (_) => controller.add(null),
            )
            .subscribe((status, _) {
              // 연결이 (다시) 붙으면 그사이 놓친 변화가 있을 수 있다.
              if (status == RealtimeSubscribeStatus.subscribed &&
                  !controller.isClosed) {
                controller.add(null);
              }
            });
      },
      onCancel: () async {
        final current = channel;
        channel = null;
        if (current != null) await client.removeChannel(current);
        await controller.close();
      },
    );
    return controller.stream;
  }
}

/// Supabase에 올린 서버 함수로 동작하는 온라인 서버.
///
/// 로그인은 쓰지 않는다. 기기가 만든 비밀 값([secret])을 요청마다 보내고,
/// 서버는 그 해시를 사용자 ID로 쓴다. 방과 판은 서버 신호를 받을 때와
/// [pollInterval]마다 다시 읽는다.
class SupabaseBackend implements GameBackend {
  SupabaseBackend({
    required this.link,
    required String secret,
    this.pollInterval = const Duration(seconds: 4),
    DateTime Function()? now,
  }) : _secret = secret,
       _now = now ?? DateTime.now,
       uid = uidOf(secret);

  /// 서버의 yutnori.uid_of와 같은 계산.
  static String uidOf(String secret) =>
      sha256.convert(utf8.encode(secret)).toString().substring(0, 32);

  final ServerLink link;
  final String _secret;
  final DateTime Function() _now;

  /// 신호를 놓쳤을 때를 대비해 다시 읽는 간격.
  final Duration pollInterval;

  @override
  final String uid;

  final _feeds = <String, _Feed>{};

  @override
  Future<Room> createRoom({
    required String name,
    required RuleSet rules,
    required int maxPlayers,
    required bool teamMode,
  }) async {
    final data = await link.call('yut_create_room', {
      'p_secret': _secret,
      'p_name': name,
      'p_rules': encodeRules(rules),
      'p_max_players': maxPlayers,
      'p_team_mode': teamMode,
    });
    return _decodeRoom(data);
  }

  @override
  Future<Room> joinRoom(String code, String name) async {
    final data = await link.call('yut_join_room', {
      'p_secret': _secret,
      'p_code': _key(code),
      'p_name': name,
    });
    return _decodeRoom(data);
  }

  @override
  Future<void> leaveRoom(String code) => _act(code, 'yut_leave_room', {});

  @override
  Future<void> startGame(String code) => _act(code, 'yut_start_game', {});

  @override
  Future<void> throwYut(String code, int version) =>
      _act(code, 'yut_throw', {'p_version': version});

  @override
  Future<void> move(String code, int version, MoveAction action) async {
    final game = await _gameAt(code, version);
    if (game == null) throw const BackendException('이미 진행된 차례입니다');
    await _act(code, 'yut_move', {
      'p_version': version,
      ..._moveParams(game.state, action),
    });
  }

  @override
  Future<void> claimTimeout(String code, int version) async {
    final game = await _gameAt(code, version);
    if (game == null || game.state.phase == Phase.finished) return;
    final state = game.state;
    await _act(code, 'yut_claim_timeout', {
      'p_version': version,
      // 던질 차례면 서버가 던진다. 움직일 차례면 대신 둘 수를 골라 보낸다.
      if (state.phase == Phase.moving)
        ..._moveParams(state, chooseMove(state, AiLevel.normal)),
    });
  }

  @override
  Stream<Room?> watchRoom(String code) =>
      _watch(code, (feed) => feed.room, (feed) => feed.rooms.stream);

  @override
  Stream<OnlineGame?> watchGame(String code) =>
      _watch(code, (feed) => feed.game, (feed) => feed.games.stream);

  String _key(String code) => code.trim().toUpperCase();

  /// 이동은 기기가 엔진으로 계산한 결과를 함께 보내고, 서버가 그것을 검사한다.
  Map<String, dynamic> _moveParams(GameState state, MoveAction action) {
    try {
      return {
        'p_action': encodeAction(action),
        'p_state': encodeState(apply(state, action).state),
      };
    } on IllegalActionError {
      throw const BackendException('둘 수 없는 수입니다');
    }
  }

  /// 서버 함수를 부르고, 보고 있는 방이면 결과를 바로 다시 읽는다.
  Future<void> _act(
    String code,
    String function,
    Map<String, dynamic> params,
  ) async {
    final key = _key(code);
    await link.call(function, {'p_secret': _secret, 'p_code': key, ...params});
    final feed = _feeds[key];
    if (feed != null) await _refresh(feed);
  }

  /// [version]인 판. 서버가 이미 다른 버전이면 null.
  Future<OnlineGame?> _gameAt(String code, int version) async {
    final key = _key(code);
    final known = _feeds[key]?.game;
    if (known != null && known.version == version) return known;
    final snapshot = await _fetch(key);
    final game = snapshot.game;
    return game != null && game.version == version ? game : null;
  }

  Stream<T> _watch<T>(
    String code,
    T Function(_Feed feed) current,
    Stream<T> Function(_Feed feed) updates,
  ) {
    final key = _key(code);
    return Stream<T>.multi((out) {
      final feed = _open(key);
      // 한 번도 읽지 못했으면 "없다"와 구별되지 않으므로 첫 응답을 기다린다.
      if (feed.loaded) out.add(current(feed));
      final subscription = updates(feed).listen(out.add);
      out.onCancel = () {
        subscription.cancel();
        _close(feed);
      };
    });
  }

  _Feed _open(String key) {
    final feed = _feeds.putIfAbsent(key, () {
      final created = _Feed(key);
      created.signal = link.changes(key).listen((_) => _refresh(created));
      created.timer = Timer.periodic(pollInterval, (_) => _refresh(created));
      _refresh(created);
      return created;
    });
    feed.listeners++;
    return feed;
  }

  void _close(_Feed feed) {
    if (--feed.listeners > 0) return;
    feed.closed = true;
    feed.timer?.cancel();
    feed.signal?.cancel();
    feed.rooms.close();
    feed.games.close();
    _feeds.remove(feed.code);
  }

  /// 서버에서 다시 읽어, 달라진 것만 알린다. 연결 실패는 다음 차례에 다시 시도한다.
  Future<void> _refresh(_Feed feed) async {
    final order = ++feed.sent;
    final _Snapshot snapshot;
    try {
      snapshot = await _fetch(feed.code);
    } on BackendException {
      return;
    }
    // 늦게 도착한 옛 응답이 새 응답을 덮지 않게 한다.
    if (feed.closed || order < feed.applied) return;
    feed.applied = order;

    final first = !feed.loaded;
    feed.loaded = true;
    if (first || snapshot.roomText != feed.roomText) {
      feed.roomText = snapshot.roomText;
      feed.room = snapshot.room;
      feed.rooms.add(snapshot.room);
    }
    final game = snapshot.game;
    final known = feed.game;
    if (first ||
        (game == null) != (known == null) ||
        (game != null && known != null && game.version > known.version)) {
      feed.game = game;
      feed.games.add(game);
    }
  }

  Future<_Snapshot> _fetch(String key) async {
    final sentAt = _now();
    final data = await link.call('yut_snapshot', {'p_code': key});
    final receivedAt = _now();
    final json = Map<String, dynamic>.from(data as Map);

    // 마감 시각은 서버 시계 기준이다. 이 기기의 시계로 옮겨 둔다.
    final serverNow = DateTime.parse(json['now'] as String);
    final localNow = sentAt.add(receivedAt.difference(sentAt) ~/ 2);
    final ahead = serverNow.difference(localNow);

    final room = json['room'];
    final game = json['game'];
    return _Snapshot(
      room: room == null ? null : _decodeRoom(room),
      roomText: jsonEncode(room),
      game: game == null ? null : _decodeGame(game as Map, ahead),
    );
  }

  Room _decodeRoom(dynamic data) {
    final json = Map<String, dynamic>.from(data as Map);
    return Room(
      code: json['code'] as String,
      hostUid: json['hostUid'] as String,
      rules: decodeRules(Map<String, dynamic>.from(json['rules'] as Map)),
      maxPlayers: json['maxPlayers'] as int,
      teamMode: json['teamMode'] as bool,
      players: [
        for (final player in json['players'] as List)
          RoomPlayer(
            uid: (player as Map)['uid'] as String,
            name: player['name'] as String,
          ),
      ],
      started: json['started'] as bool,
    );
  }

  OnlineGame _decodeGame(Map<dynamic, dynamic> json, Duration serverAhead) {
    final action = json['lastAction'];
    final deadline = json['deadline'] as String?;
    return OnlineGame(
      version: json['version'] as int,
      state: decodeState(Map<String, dynamic>.from(json['state'] as Map)),
      lastAction: action == null
          ? null
          : decodeAction(Map<String, dynamic>.from(action as Map)),
      deadline: deadline == null
          ? null
          : DateTime.parse(deadline).subtract(serverAhead).toLocal(),
    );
  }
}

class _Snapshot {
  const _Snapshot({required this.room, required this.roomText, this.game});
  final Room? room;
  final String roomText;
  final OnlineGame? game;
}

/// 방 하나를 지켜보는 상태. 화면 여러 곳이 같은 방을 봐도 하나만 둔다.
class _Feed {
  _Feed(this.code);

  final String code;
  final rooms = StreamController<Room?>.broadcast();
  final games = StreamController<OnlineGame?>.broadcast();
  StreamSubscription<void>? signal;
  Timer? timer;
  int listeners = 0;
  bool loaded = false;
  bool closed = false;
  int sent = 0;
  int applied = 0;
  Room? room;
  String? roomText;
  OnlineGame? game;
}
