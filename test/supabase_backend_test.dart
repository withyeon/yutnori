import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:yut_engine/yut_engine.dart';
import 'package:yutnori/core/theme.dart';
import 'package:yutnori/game/game_controller.dart';
import 'package:yutnori/online/backend.dart';
import 'package:yutnori/online/memory_backend.dart';
import 'package:yutnori/online/online_game_controller.dart';
import 'package:yutnori/online/supabase_backend.dart';

/// 서버 함수(yut_*)를 메모리 서버로 흉내 낸 통로.
///
/// 실제 SQL을 돌리지는 않는다. 어댑터가 함수 이름과 인자를 약속대로 보내는지,
/// 응답을 제대로 읽는지를 본다.
class FakeLink implements ServerLink {
  FakeLink(this.server, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _observer = server.connect();

  final MemoryServer server;
  final DateTime Function() _now;
  final MemoryBackend _observer;
  final _bySecret = <String, MemoryBackend>{};
  final _uids = <String, String>{};
  final calls = <String>[];

  MemoryBackend _client(String secret) => _bySecret.putIfAbsent(secret, () {
    final client = server.connect();
    _uids[client.uid] = SupabaseBackend.uidOf(secret);
    return client;
  });

  String _iso(DateTime time) => time.toUtc().toIso8601String();

  Map<String, dynamic> _roomJson(Room room) => {
    'code': room.code,
    'hostUid': _uids[room.hostUid],
    'rules': encodeRules(room.rules),
    'maxPlayers': room.maxPlayers,
    'teamMode': room.teamMode,
    'players': [
      for (final p in room.players) {'uid': _uids[p.uid], 'name': p.name},
    ],
    'started': room.started,
  };

  @override
  Future<dynamic> call(String function, Map<String, dynamic> params) async {
    calls.add(function);
    final code = params['p_code'] as String?;
    if (function == 'yut_snapshot') {
      final room = await _observer.watchRoom(code!).first;
      final game = await _observer.watchGame(code).first;
      return {
        'room': room == null ? null : _roomJson(room),
        'game': game == null
            ? null
            : {
                'version': game.version,
                'state': encodeState(game.state),
                'lastAction': game.lastAction == null
                    ? null
                    : encodeAction(game.lastAction!),
                'deadline': game.deadline == null ? null : _iso(game.deadline!),
              },
        'now': _iso(_now()),
      };
    }
    final client = _client(params['p_secret'] as String);
    switch (function) {
      case 'yut_create_room':
        return _roomJson(
          await client.createRoom(
            name: params['p_name'] as String,
            rules: decodeRules(
              Map<String, dynamic>.from(params['p_rules'] as Map),
            ),
            maxPlayers: params['p_max_players'] as int,
            teamMode: params['p_team_mode'] as bool,
          ),
        );
      case 'yut_join_room':
        return _roomJson(
          await client.joinRoom(code!, params['p_name'] as String),
        );
      case 'yut_leave_room':
        return client.leaveRoom(code!);
      case 'yut_start_game':
        return client.startGame(code!);
      case 'yut_throw':
        return client.throwYut(code!, params['p_version'] as int);
      case 'yut_move':
        final action = decodeAction(
          Map<String, dynamic>.from(params['p_action'] as Map),
        ) as MoveAction;
        final game = (await _observer.watchGame(code!).first)!;
        // 기기가 계산해 보낸 판이 엔진의 결과와 같아야 한다.
        expect(params['p_state'], encodeState(apply(game.state, action).state));
        return client.move(code, params['p_version'] as int, action);
      case 'yut_claim_timeout':
        return client.claimTimeout(code!, params['p_version'] as int);
    }
    throw StateError('모르는 함수: $function');
  }

  @override
  Stream<void> changes(String code) {
    late final StreamController<void> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    controller = StreamController<void>(
      onListen: () {
        subscriptions
          ..add(_observer.watchRoom(code).listen((_) => controller.add(null)))
          ..add(_observer.watchGame(code).listen((_) => controller.add(null)));
      },
      onCancel: () {
        for (final s in subscriptions) {
          s.cancel();
        }
      },
    );
    return controller.stream;
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

SupabaseBackend connect(FakeLink link, String name) => SupabaseBackend(
  link: link,
  secret: '$name-secret-0123456789-0123456789-0123456789',
  pollInterval: const Duration(seconds: 30),
);

OnlineGameController controllerFor(
  GameBackend backend,
  Room room,
  OnlineGame game,
) {
  return OnlineGameController(
    backend: backend,
    room: room,
    initial: game,
    teams: [
      for (var t = 0; t < room.players.length; t++)
        TeamInfo(AppTheme.teamNames[t], AppTheme.teamColors[t]),
    ],
    throwDuration: Duration.zero,
    stepDuration: Duration.zero,
    timeoutStagger: const Duration(milliseconds: 50),
  );
}

void main() {
  test('방을 만들고 들어와 시작하면 양쪽이 같은 방을 본다', () async {
    final link = FakeLink(MemoryServer(random: Random(1)));
    final host = connect(link, 'host');
    final friend = connect(link, 'friend');

    final created = await host.createRoom(
      name: '하나',
      rules: const RuleSet(pieceCount: 3),
      maxPlayers: 2,
      teamMode: false,
    );
    expect(created.hostUid, host.uid);
    expect(created.rules.pieceCount, 3);

    final seen = <Room?>[];
    final subscription = host.watchRoom(created.code).listen(seen.add);
    // 코드는 소문자로 쳐도 된다.
    final joined = await friend.joinRoom(created.code.toLowerCase(), '둘');
    expect(joined.seatOf(friend.uid), 1);
    await settle();
    await settle();
    expect(seen.last!.players.map((p) => p.name), ['하나', '둘']);

    await host.startGame(created.code);
    final game = await host
        .watchGame(created.code)
        .firstWhere((g) => g != null);
    expect(game!.version, 0);
    await settle();
    expect(seen.last!.started, isTrue);
    await subscription.cancel();
  });

  test('방이 없어지면 null이 온다', () async {
    final link = FakeLink(MemoryServer(random: Random(2)));
    final host = connect(link, 'host');
    final room = await host.createRoom(
      name: '하나',
      rules: const RuleSet(),
      maxPlayers: 2,
      teamMode: false,
    );
    final seen = <Room?>[];
    final subscription = host.watchRoom(room.code).listen(seen.add);
    await settle();
    await host.leaveRoom(room.code);
    await settle();
    expect(seen.first, isNotNull);
    expect(seen.last, isNull);
    await subscription.cancel();
  });

  test('서버가 거절하면 그 문구가 전달된다', () async {
    final link = FakeLink(MemoryServer(random: Random(3)));
    final host = connect(link, 'host');
    final friend = connect(link, 'friend');
    final room = await host.createRoom(
      name: '하나',
      rules: const RuleSet(),
      maxPlayers: 2,
      teamMode: false,
    );
    await friend.joinRoom(room.code, '둘');
    await expectLater(
      friend.startGame(room.code),
      throwsA(
        isA<BackendException>().having(
          (e) => e.message,
          'message',
          '방장만 시작할 수 있습니다',
        ),
      ),
    );
    await host.startGame(room.code);
    await expectLater(
      friend.throwYut(room.code, 0),
      throwsA(isA<BackendException>()),
    );
  });

  test('두 기기가 같은 판을 보며 끝까지 둔다', () async {
    final link = FakeLink(MemoryServer(random: Random(4)));
    final clients = [connect(link, 'host'), connect(link, 'friend')];
    var room = await clients[0].createRoom(
      name: '하나',
      rules: const RuleSet(pieceCount: 2, turnSeconds: 0),
      maxPlayers: 2,
      teamMode: false,
    );
    room = await clients[1].joinRoom(room.code, '둘');
    await clients[0].startGame(room.code);
    final first = await clients[0]
        .watchGame(room.code)
        .firstWhere((g) => g != null);
    final controllers = [
      for (final c in clients) controllerFor(c, room, first!),
    ];
    final random = Random(14);

    var guard = 0;
    while (controllers.first.state.phase != Phase.finished) {
      final mine = controllers.where((c) => c.localTurn).toList();
      expect(mine, hasLength(1), reason: '차례인 기기는 하나여야 한다');
      final c = mine.single;
      if (c.canThrow) {
        await c.throwYut();
      } else if (c.moves.isNotEmpty) {
        await c.move(c.moves[random.nextInt(c.moves.length)]);
      }
      for (
        var i = 0;
        i < 50 &&
            (controllers.any((x) => x.busy) ||
                controllers.map((x) => x.version).toSet().length > 1);
        i++
      ) {
        await settle();
      }
      expect(controllers.map((x) => x.version).toSet(), hasLength(1));
      expect(
        controllers.map((x) => encodeState(x.state).toString()).toSet(),
        hasLength(1),
      );
      expect(++guard, lessThan(5000));
    }
    expect(controllers.first.message, contains('승리'));
    expect(link.calls, contains('yut_move'));
    for (final c in controllers) {
      c.dispose();
    }
  });

  test('마감 시각을 이 기기의 시계로 옮기고, 시간이 지나면 차례가 넘어간다', () async {
    // 서버 시계가 이 기기보다 한 시간 빠르다.
    DateTime serverNow() => DateTime.now().add(const Duration(hours: 1));
    final link = FakeLink(
      MemoryServer(random: Random(5), now: serverNow),
      now: serverNow,
    );
    final clients = [connect(link, 'host'), connect(link, 'friend')];
    var room = await clients[0].createRoom(
      name: '하나',
      rules: const RuleSet(pieceCount: 2, turnSeconds: 1),
      maxPlayers: 2,
      teamMode: false,
    );
    room = await clients[1].joinRoom(room.code, '둘');
    await clients[0].startGame(room.code);
    final first = await clients[1]
        .watchGame(room.code)
        .firstWhere((g) => g != null);
    final left = first!.deadline!.difference(DateTime.now());
    expect(left.inMilliseconds, inInclusiveRange(500, 1100));

    // 0번 자리 사람은 앱을 꺼 두었고, 1번 자리만 접속해 있다.
    final watcher = controllerFor(clients[1], room, first);
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    expect(watcher.version, greaterThan(0));
    expect(link.calls, contains('yut_claim_timeout'));
    watcher.dispose();
  });
}
