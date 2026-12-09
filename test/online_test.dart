import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';
import 'package:yutnori/core/theme.dart';
import 'package:yutnori/game/game_controller.dart';
import 'package:yutnori/main.dart';
import 'package:yutnori/online/backend.dart';
import 'package:yutnori/online/memory_backend.dart';
import 'package:yutnori/online/online_game_controller.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

Matcher rejects(String part) => throwsA(
  isA<BackendException>().having((e) => e.message, 'message', contains(part)),
);

/// 방을 만들어 [count]명이 들어오고 시작한 상태.
Future<(Room, List<MemoryBackend>)> startedRoom(
  MemoryServer server, {
  int count = 2,
  bool teamMode = false,
  RuleSet rules = const RuleSet(pieceCount: 2),
}) async {
  final clients = [for (var i = 0; i < count; i++) server.connect()];
  var room = await clients[0].createRoom(
    name: '하나',
    rules: rules,
    maxPlayers: count,
    teamMode: teamMode,
  );
  for (var i = 1; i < count; i++) {
    room = await clients[i].joinRoom(room.code, '손님$i');
  }
  await clients[0].startGame(room.code);
  room = (await clients[0].watchRoom(room.code).first)!;
  return (room, clients);
}

OnlineGameController controllerFor(
  MemoryBackend backend,
  Room room,
  OnlineGame game,
) {
  return OnlineGameController(
    backend: backend,
    room: room,
    initial: game,
    teams: [
      for (var t = 0; t < (room.teamMode ? 2 : room.players.length); t++)
        TeamInfo(AppTheme.teamNames[t], AppTheme.teamColors[t]),
    ],
    throwDuration: Duration.zero,
    stepDuration: Duration.zero,
    timeoutStagger: const Duration(milliseconds: 50),
  );
}

void main() {
  group('방', () {
    test('코드로 들어오고, 정원이 차거나 시작하면 막는다', () async {
      final server = MemoryServer(random: Random(1));
      final a = server.connect();
      final b = server.connect();
      final c = server.connect();
      final room = await a.createRoom(
        name: '하나',
        rules: const RuleSet(),
        maxPlayers: 2,
        teamMode: false,
      );
      expect(room.code, hasLength(6));
      await expectLater(b.joinRoom('ZZZZZZ', '둘'), rejects('찾을 수 없습니다'));
      await expectLater(b.startGame(room.code), rejects('방장만'));
      await expectLater(a.startGame(room.code), rejects('2명 이상'));

      final joined = await b.joinRoom(room.code.toLowerCase(), '둘');
      expect(joined.players.map((p) => p.name), ['하나', '둘']);
      await expectLater(c.joinRoom(room.code, '셋'), rejects('가득'));

      await a.startGame(room.code);
      // 이미 들어와 있던 사람은 다시 접속할 수 있다.
      expect((await b.joinRoom(room.code, '둘')).started, isTrue);
    });

    test('방장이 나가면 다음 사람이 방장이 되고, 모두 나가면 방이 없어진다', () async {
      final server = MemoryServer(random: Random(2));
      final a = server.connect();
      final b = server.connect();
      final room = await a.createRoom(
        name: '하나',
        rules: const RuleSet(),
        maxPlayers: 3,
        teamMode: false,
      );
      await b.joinRoom(room.code, '둘');
      await a.leaveRoom(room.code);
      expect((await b.watchRoom(room.code).first)!.hostUid, b.uid);
      await b.leaveRoom(room.code);
      expect(await b.watchRoom(room.code).first, isNull);
    });

    test('팀전은 4명이 모여야 하고 자리가 청·홍·청·홍이 된다', () async {
      final server = MemoryServer(random: Random(3));
      final (room, _) = await startedRoom(server, count: 4, teamMode: true);
      expect(room.seatTeams, [0, 1, 0, 1]);
      final a = server.connect();
      await expectLater(
        a.createRoom(
          name: '하나',
          rules: const RuleSet(),
          maxPlayers: 3,
          teamMode: true,
        ),
        rejects('4명'),
      );
    });
  });

  group('서버 규칙', () {
    test('차례가 아니거나 버전이 지난 요청은 거절한다', () async {
      final server = MemoryServer(random: Random(4));
      final (room, clients) = await startedRoom(server);
      await expectLater(
        clients[1].throwYut(room.code, 0),
        rejects('내 차례가 아닙니다'),
      );
      await clients[0].throwYut(room.code, 0);
      await expectLater(clients[0].throwYut(room.code, 0), rejects('이미 진행된'));
      final outsider = server.connect();
      await expectLater(
        outsider.claimTimeout(room.code, 1),
        rejects('참가자가 아닙니다'),
      );
    });

    test('둘 수 없는 수는 거절한다', () async {
      final server = MemoryServer(random: Random(5));
      final (room, clients) = await startedRoom(server);
      var game = (await clients[0].watchGame(room.code).first)!;
      while (game.state.phase != Phase.moving) {
        final seat = game.state.seat;
        await clients[seat].throwYut(room.code, game.version);
        game = (await clients[0].watchGame(room.code).first)!;
      }
      final seat = game.state.seat;
      await expectLater(
        clients[seat].move(
          room.code,
          game.version,
          const MoveAction(Yut.do_, 17),
        ),
        rejects('둘 수 없는 수'),
      );
    });

    test('제한 시간이 지나야 대신 진행하고, 지나면 한 번만 진행한다', () async {
      var now = DateTime(2026, 12, 9, 12);
      final server = MemoryServer(random: Random(6), now: () => now);
      final (room, clients) = await startedRoom(
        server,
        rules: const RuleSet(pieceCount: 2, turnSeconds: 30),
      );
      Future<OnlineGame> game() async =>
          (await clients[0].watchGame(room.code).first)!;

      expect((await game()).deadline, now.add(const Duration(seconds: 30)));
      now = now.add(const Duration(seconds: 29));
      await clients[1].claimTimeout(room.code, 0);
      expect((await game()).version, 0);

      now = now.add(const Duration(seconds: 2));
      await clients[1].claimTimeout(room.code, 0);
      await clients[0].claimTimeout(room.code, 0);
      final after = await game();
      expect(after.version, 1);
      expect(after.lastAction, isA<ThrowAction>());
      expect(after.deadline, now.add(const Duration(seconds: 30)));
    });
  });

  group('온라인 컨트롤러', () {
    for (final (count, teamMode) in [(2, false), (3, false), (4, true)]) {
      test('$count명${teamMode ? ' 팀전' : ''}: 기기마다 같은 판을 보며 끝까지 둔다', () async {
        final server = MemoryServer(random: Random(count));
        final (room, clients) = await startedRoom(
          server,
          count: count,
          teamMode: teamMode,
          rules: const RuleSet(pieceCount: 2, turnSeconds: 0),
        );
        final first = (await clients[0].watchGame(room.code).first)!;
        final controllers = [
          for (final c in clients) controllerFor(c, room, first),
        ];
        final random = Random(count + 10);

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
          // 모든 기기가 서버 상태를 따라잡을 때까지 기다린다.
          for (var i = 0; i < 20 && controllers.any((x) => x.busy); i++) {
            await settle();
          }
          final versions = controllers.map((x) => x.version).toSet();
          expect(versions, hasLength(1), reason: '기기마다 버전이 다르다');
          final states = controllers
              .map((x) => encodeState(x.state).toString())
              .toSet();
          expect(states, hasLength(1), reason: '기기마다 판이 다르다');
          expect(++guard, lessThan(5000));
        }
        expect(controllers.map((c) => c.state.winner).toSet(), hasLength(1));
        expect(controllers.first.message, contains('승리'));
        for (final c in controllers) {
          c.dispose();
        }
      });
    }

    test('내 차례가 아니면 입력을 받지 않는다', () async {
      final server = MemoryServer(random: Random(7));
      final (room, clients) = await startedRoom(server);
      final first = (await clients[0].watchGame(room.code).first)!;
      final other = controllerFor(clients[1], room, first);
      expect(other.canThrow, isFalse);
      await other.throwYut();
      await settle();
      expect(other.version, 0);
      other.dispose();
    });

    test('자리를 비운 사람의 차례는 제한 시간 뒤에 넘어간다', () async {
      final server = MemoryServer(random: Random(8));
      final (room, clients) = await startedRoom(
        server,
        rules: const RuleSet(pieceCount: 2, turnSeconds: 1),
      );
      final first = (await clients[0].watchGame(room.code).first)!;
      // 0번 자리 사람은 앱을 꺼 두었고, 1번 자리만 접속해 있다.
      final watcher = controllerFor(clients[1], room, first);
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      expect(watcher.version, greaterThan(0));
      expect(watcher.lastThrow, isNotNull);
      watcher.dispose();
    });
  });

  testWidgets('방을 만들고 친구가 들어오면 시작해 게임 화면으로 간다', (tester) async {
    final server = MemoryServer(random: Random(9));
    final host = server.connect();
    final friend = server.connect();
    await tester.pumpWidget(YutnoriApp(backend: host));

    await tester.tap(find.text('온라인 친구 방'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('방 만들기'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('방 만들기'));
    await tester.pumpAndSettle();
    expect(find.text('대기실'), findsOneWidget);
    expect(find.text('참가자 1/2'), findsOneWidget);
    expect(find.text('2명 이상 모이면 시작할 수 있습니다'), findsOneWidget);

    final code = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .data!;
    await friend.joinRoom(code, '친구');
    await tester.pumpAndSettle();
    expect(find.text('참가자 2/2'), findsOneWidget);
    expect(find.text('친구'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();
    expect(find.text('손님 차례'), findsOneWidget);
    expect(find.text('윷 던지기'), findsOneWidget);

    // 화면을 닫아 제한 시간 타이머를 정리한다.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('서버가 없으면 온라인 방은 막혀 있다', (tester) async {
    await tester.pumpWidget(const YutnoriApp());
    await tester.tap(find.text('온라인 친구 방'));
    await tester.pumpAndSettle();
    expect(find.text('대기실'), findsNothing);
    expect(find.text('새 방 만들기'), findsNothing);
  });
}
