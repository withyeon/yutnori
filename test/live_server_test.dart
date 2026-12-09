// 실제 Supabase 서버에 붙어 보는 시험. 평소 `flutter test`에서는 건너뛴다.
//
//   flutter test test/live_server_test.dart --dart-define=LIVE_SERVER=true
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase/supabase.dart';
import 'package:yut_engine/yut_engine.dart';
import 'package:yutnori/core/theme.dart';
import 'package:yutnori/game/game_controller.dart';
import 'package:yutnori/online/backend.dart';
import 'package:yutnori/online/connect.dart';
import 'package:yutnori/online/online_game_controller.dart';
import 'package:yutnori/online/supabase_backend.dart';

const live = bool.fromEnvironment('LIVE_SERVER');

String newSecret() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// 기기 한 대. 기기마다 연결을 따로 맺는다.
(SupabaseBackend, SupabaseClient) device({Duration? poll}) {
  final client = SupabaseClient(supabaseUrl, supabaseKey);
  final backend = SupabaseBackend(
    link: SupabaseLink(client),
    secret: newSecret(),
    // 기본값은 길게 잡아, 상대의 수를 서버 신호로만 알게 한다.
    pollInterval: poll ?? const Duration(minutes: 5),
  );
  return (backend, client);
}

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
    timeoutStagger: const Duration(milliseconds: 500),
  );
}

Future<void> until(bool Function() done, {int seconds = 10}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!done() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
}

void main() {
  test(
    '실제 서버: 두 기기가 서버 신호만으로 같은 판을 보며 끝까지 둔다',
    () async {
      final (host, hostClient) = device();
      final (friend, friendClient) = device();
      var room = await host.createRoom(
        name: '하나',
        rules: const RuleSet(pieceCount: 2),
        maxPlayers: 2,
        teamMode: false,
      );
      expect(room.hostUid, host.uid);

      // 대기실: 친구가 들어온 것을 방장이 신호로 안다.
      final rooms = <Room?>[];
      final roomSubscription = host.watchRoom(room.code).listen(rooms.add);
      await until(() => rooms.isNotEmpty);
      // 신호 채널이 붙을 시간을 준다.
      await Future<void>.delayed(const Duration(seconds: 2));
      room = await friend.joinRoom(room.code, '둘');
      await until(() => rooms.last?.players.length == 2);
      expect(rooms.last!.players.map((p) => p.name), ['하나', '둘']);

      final friendGames = <OnlineGame?>[];
      final gameSubscription = friend
          .watchGame(room.code)
          .listen(friendGames.add);
      await until(() => friendGames.isNotEmpty);
      await Future<void>.delayed(const Duration(seconds: 2));
      await host.startGame(room.code);
      await until(() => friendGames.last != null);
      final first = friendGames.last!;
      expect(first.version, 0);
      expect(first.deadline, isNotNull);

      final controllers = [
        controllerFor(host, room, first),
        controllerFor(friend, room, first),
      ];
      await gameSubscription.cancel();
      await roomSubscription.cancel();

      final random = Random(3);
      var actions = 0;
      while (controllers.first.state.phase != Phase.finished) {
        final mine = controllers.where((c) => c.localTurn).toList();
        expect(mine, hasLength(1), reason: '차례인 기기는 하나여야 한다');
        final c = mine.single;
        final before = c.version;
        if (c.canThrow) {
          await c.throwYut();
        } else {
          await c.move(c.moves[random.nextInt(c.moves.length)]);
        }
        expect(c.message, isNot(contains('수 없')), reason: '서버가 거절했다');
        await until(
          () => controllers.every((x) => x.version > before && !x.busy),
        );
        expect(controllers.map((x) => x.version).toSet(), {
          before + 1,
        }, reason: '상대 기기가 신호를 받지 못했다');
        expect(
          controllers.map((x) => encodeState(x.state).toString()).toSet(),
          hasLength(1),
        );
        expect(++actions, lessThan(2000));
      }
      expect(controllers.first.message, contains('승리'));
      // ignore: avoid_print
      print('행동 $actions번으로 끝남, 승자 ${controllers.first.state.winner}');
      for (final c in controllers) {
        c.dispose();
      }
      await hostClient.dispose();
      await friendClient.dispose();
    },
    skip: live ? false : '실제 서버 시험은 LIVE_SERVER=true일 때만 돈다',
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    '실제 서버: 자리를 비운 사람의 차례는 제한 시간 뒤에 넘어간다',
    () async {
      final (host, hostClient) = device();
      final (friend, friendClient) = device();
      var room = await host.createRoom(
        name: '하나',
        rules: const RuleSet(pieceCount: 2, turnSeconds: 10),
        maxPlayers: 2,
        teamMode: false,
      );
      room = await friend.joinRoom(room.code, '둘');
      await host.startGame(room.code);
      final first = await friend
          .watchGame(room.code)
          .firstWhere((g) => g != null);
      final left = first!.deadline!.difference(DateTime.now());
      expect(left.inSeconds, inInclusiveRange(7, 10));

      // 방장은 앱을 꺼 두었고 친구만 접속해 있다.
      final watcher = controllerFor(friend, room, first);
      await until(() => watcher.version > 0, seconds: 20);
      expect(watcher.version, greaterThan(0));
      expect(watcher.lastThrow, isNotNull);
      watcher.dispose();
      await hostClient.dispose();
      await friendClient.dispose();
    },
    skip: live ? false : '실제 서버 시험은 LIVE_SERVER=true일 때만 돈다',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
