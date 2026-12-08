import 'dart:math';

import 'package:test/test.dart';
import 'package:yut_engine/yut_engine.dart';

ThrowAction thrown(Yut? result) => ThrowAction(
    ThrowOutcome(result: result, flats: const [false, false, false, false]));

/// 원하는 배치에서 시작하는 2팀 상태. 0번 팀이 움직일 차례다.
GameState movingState({
  RuleSet rules = const RuleSet(),
  List<List<int>> mine = const [],
  List<int> mineCounts = const [],
  List<List<int>> theirs = const [],
  int? myHome,
  int myFinished = 0,
  required List<Yut> pending,
  int throwsLeft = 0,
}) {
  final myStacks = [
    for (var i = 0; i < mine.length; i++)
      PieceStack(
          trail: mine[i], count: i < mineCounts.length ? mineCounts[i] : 1),
  ];
  final myOnBoard = myStacks.fold(0, (s, e) => s + e.count);
  return GameState(
    rules: rules,
    seatTeams: const [0, 1],
    teams: [
      TeamState(
        home: myHome ?? rules.pieceCount - myOnBoard - myFinished,
        finished: myFinished,
        stacks: myStacks,
      ),
      TeamState(
        home: rules.pieceCount - theirs.length,
        finished: 0,
        stacks: [for (final t in theirs) PieceStack(trail: t, count: 1)],
      ),
    ],
    seat: 0,
    phase: Phase.moving,
    throwsLeft: throwsLeft,
    pending: pending,
  );
}

/// [from] 칸의 말(또는 새 말)에 [result]를 썼을 때의 수.
MoveOption option(GameState s, Yut result, int? from) =>
    legalMoves(s).firstWhere((o) => o.result == result && o.fromNode == from);

void main() {
  group('윷판 길', () {
    test('새 말은 첫 칸부터 센다', () {
      final s = movingState(pending: [Yut.do_, Yut.mo]);
      expect(option(s, Yut.do_, null).path, [1]);
      expect(option(s, Yut.mo, null).path, [1, 2, 3, 4, 5]);
    });

    test('모에 멈춰 있다가 출발하면 지름길로 든다', () {
      final s = movingState(mine: [
        [1, 2, 3, 4, 5]
      ], pending: [
        Yut.do_,
        Yut.geol
      ]);
      expect(option(s, Yut.do_, 5).path, [20]);
      expect(option(s, Yut.geol, 5).path, [20, 21, 22]);
    });

    test('모를 지나치면 바깥 길로 간다', () {
      final s = movingState(mine: [
        [1, 2, 3]
      ], pending: [
        Yut.geol
      ]);
      expect(option(s, Yut.geol, 3).path, [4, 5, 6]);
    });

    test('뒷모에서 출발하면 지름길로 든다', () {
      final s = movingState(mine: [
        [9, 10]
      ], pending: [
        Yut.gae
      ]);
      expect(option(s, Yut.gae, 10).path, [25, 26]);
    });

    test('방에서 출발하면 참먹이 쪽으로 간다', () {
      final s = movingState(mine: [
        [20, 21, 22]
      ], pending: [
        Yut.do_,
        Yut.geol,
        Yut.yut
      ]);
      expect(option(s, Yut.do_, 22).path, [27]);
      final geol = option(s, Yut.geol, 22);
      expect(geol.path, [27, 28, 0]);
      expect(geol.finishes, isFalse, reason: '참먹이에 딱 서면 아직 난 것이 아니다');
      expect(option(s, Yut.yut, 22).finishes, isTrue);
    });

    test('방을 지나칠 때는 타고 온 대각선을 따라간다', () {
      final fromMo = movingState(mine: [
        [5, 20]
      ], pending: [
        Yut.geol
      ]);
      expect(option(fromMo, Yut.geol, 20).path, [21, 22, 23]);
      final fromDwitMo = movingState(mine: [
        [10, 25]
      ], pending: [
        Yut.geol
      ]);
      expect(option(fromDwitMo, Yut.geol, 25).path, [26, 22, 27]);
    });

    test('찌모를 거쳐 바깥 길로 이어진다', () {
      final s = movingState(mine: [
        [22, 23, 24]
      ], pending: [
        Yut.do_,
        Yut.gae
      ]);
      expect(option(s, Yut.do_, 24).path, [15]);
      expect(option(s, Yut.gae, 24).path, [15, 16]);
    });

    test('참먹이를 지나야 난다', () {
      final s = movingState(mine: [
        [18, 19]
      ], pending: [
        Yut.do_,
        Yut.gae
      ]);
      expect(option(s, Yut.do_, 19).finishes, isFalse);
      expect(option(s, Yut.do_, 19).path, [0]);
      expect(option(s, Yut.gae, 19).finishes, isTrue);
    });

    test('모든 칸의 위치가 서로 다르다', () {
      final seen = <String>{};
      for (var n = 0; n < Board.nodeCount; n++) {
        final (x, y) = Board.position(n);
        expect(
            seen.add('${x.toStringAsFixed(3)},${y.toStringAsFixed(3)}'), isTrue,
            reason: '칸 $n');
      }
    });
  });

  group('빽도', () {
    test('지나온 길로 한 칸 돌아간다', () {
      final s = movingState(mine: [
        [10, 25, 26, 22]
      ], pending: [
        Yut.backDo
      ]);
      final r = apply(s, MoveAction(Yut.backDo, 22));
      expect(r.state.teams[0].stacks.single.trail, [10, 25, 26]);
    });

    test('도 자리에서 빽도면 참먹이로 가고, 다음에 앞으로 가면 난다', () {
      var s = movingState(mine: [
        [1]
      ], pending: [
        Yut.backDo,
        Yut.do_
      ]);
      s = apply(s, MoveAction(Yut.backDo, 1)).state;
      expect(s.teams[0].stackAt(0), isNotNull);
      expect(option(s, Yut.do_, 0).finishes, isTrue);
    });

    test('판에 말이 없으면 버리고 턴을 넘긴다', () {
      final s = GameState.initial(seatTeams: const [0, 1]);
      final r = apply(s, thrown(Yut.backDo));
      expect(r.events.whereType<DiscardedEvent>().single.results, [Yut.backDo]);
      expect(r.state.seat, 1);
      expect(r.state.phase, Phase.throwing);
    });

    test('도로 치는 옵션이면 새 말이 한 칸 나간다', () {
      const rules = RuleSet(backDoWithoutPiece: BackDoWithoutPiece.asDo);
      var s = GameState.initial(rules: rules, seatTeams: const [0, 1]);
      s = apply(s, thrown(Yut.backDo)).state;
      expect(s.phase, Phase.moving);
      s = apply(s, const MoveAction(Yut.backDo, null)).state;
      expect(s.teams[0].stacks.single.trail, [1]);
    });

    test('빽도를 끄면 도로 친다', () {
      var s = GameState.initial(
          rules: const RuleSet(backDo: false), seatTeams: const [0, 1]);
      s = apply(s, thrown(Yut.backDo)).state;
      expect(s.pending, [Yut.do_]);
    });

    test('새 말을 먼저 올리면 남은 빽도를 그 말에 쓸 수 있다', () {
      var s = movingState(pending: [Yut.backDo, Yut.do_]);
      expect(legalMoves(s).map((o) => o.result).toSet(), {Yut.do_});
      s = apply(s, const MoveAction(Yut.do_, null)).state;
      expect(s.phase, Phase.moving);
      s = apply(s, const MoveAction(Yut.backDo, 1)).state;
      expect(s.teams[0].stackAt(0), isNotNull);
    });
  });

  group('던지기와 턴', () {
    test('윷·모는 한 번 더 던지고, 결과를 모았다가 골라 쓴다', () {
      var s = GameState.initial(seatTeams: const [0, 1]);
      s = apply(s, thrown(Yut.yut)).state;
      expect(s.phase, Phase.throwing);
      s = apply(s, thrown(Yut.mo)).state;
      s = apply(s, thrown(Yut.gae)).state;
      expect(s.phase, Phase.moving);
      expect(s.pending, [Yut.yut, Yut.mo, Yut.gae]);
      s = apply(s, const MoveAction(Yut.gae, null)).state;
      s = apply(s, const MoveAction(Yut.mo, 2)).state;
      expect(s.teams[0].stackAt(7), isNotNull);
      expect(s.seat, 0);
      s = apply(s, const MoveAction(Yut.yut, null)).state;
      expect(s.seat, 1);
    });

    test('낙이면 그 던지기는 무효다', () {
      var s = GameState.initial(
          rules: const RuleSet(nak: true), seatTeams: const [0, 1]);
      s = apply(s, thrown(null)).state;
      expect(s.seat, 1);
      expect(s.pending, isEmpty);
    });

    test('2대2 팀전은 자리 순서대로 돌고 같은 팀 말을 함께 쓴다', () {
      var s = GameState.initial(seatTeams: const [0, 1, 0, 1]);
      s = apply(s, thrown(Yut.do_)).state;
      s = apply(s, const MoveAction(Yut.do_, null)).state;
      expect(s.seat, 1);
      s = apply(s, thrown(Yut.gae)).state;
      s = apply(s, const MoveAction(Yut.gae, null)).state;
      expect(s.seat, 2);
      expect(s.team, 0);
      s = apply(s, thrown(Yut.gae)).state;
      expect(legalMoves(s).any((o) => o.fromNode == 1), isTrue);
    });

    test('차례가 아닌 행동은 거부한다', () {
      final s = GameState.initial(seatTeams: const [0, 1]);
      expect(() => apply(s, const MoveAction(Yut.do_, null)),
          throwsA(isA<IllegalActionError>()));
      final m = movingState(pending: [Yut.do_]);
      expect(
          () => apply(m, thrown(Yut.do_)), throwsA(isA<IllegalActionError>()));
      expect(() => apply(m, const MoveAction(Yut.gae, null)),
          throwsA(isA<IllegalActionError>()));
    });
  });

  group('잡기와 업기', () {
    test('상대 말을 잡으면 집으로 보내고 한 번 더 던진다', () {
      final s = movingState(mine: [
        [1]
      ], theirs: [
        [1, 2, 3]
      ], pending: [
        Yut.gae
      ]);
      final r = apply(s, const MoveAction(Yut.gae, 1));
      expect(r.state.teams[1].stacks, isEmpty);
      expect(r.state.teams[1].home, 4);
      expect(r.state.seat, 0);
      expect(r.state.phase, Phase.throwing);
      expect(r.events.whereType<CapturedEvent>().single.node, 3);
    });

    test('윷·모로 잡으면 기본 규칙에서는 추가로 얹어 주지 않는다', () {
      final s = movingState(theirs: [
        [1, 2, 3, 4]
      ], pending: [
        Yut.yut
      ]);
      final r = apply(s, const MoveAction(Yut.yut, null));
      expect(r.state.teams[1].home, 4);
      expect(r.state.seat, 1);
    });

    test('겹쳐 주는 옵션이면 윷·모로 잡아도 한 번 더 던진다', () {
      final s = movingState(
        rules: const RuleSet(stackCaptureBonus: true),
        theirs: [
          [1, 2, 3, 4]
        ],
        pending: [Yut.yut],
      );
      final r = apply(s, const MoveAction(Yut.yut, null));
      expect(r.state.seat, 0);
      expect(r.state.throwsLeft, 1);
    });

    test('같은 칸의 우리 말은 업혀서 함께 움직이고 함께 난다', () {
      // 말 하나를 18에 두고, 다른 말을 17에서 한 칸 보내 업는다.
      var s = movingState(mine: [
        [18],
        [17]
      ], pending: [
        Yut.do_,
        Yut.geol
      ]);
      s = apply(s, const MoveAction(Yut.do_, 17)).state;
      final stack = s.teams[0].stacks.single;
      expect(stack.count, 2);
      expect(stack.node, 18);
      final r = apply(s, const MoveAction(Yut.geol, 18));
      expect(r.state.teams[0].finished, 2);
      expect(r.state.teams[0].stacks, isEmpty);
    });

    test('업은 말이 잡히면 모두 집으로 간다', () {
      var s = movingState(mine: [
        [2]
      ], pending: [
        Yut.do_
      ]);
      s = GameState(
        rules: s.rules,
        seatTeams: s.seatTeams,
        teams: [
          s.teams[0],
          TeamState(home: 1, finished: 0, stacks: [
            PieceStack(trail: const [3], count: 3)
          ]),
        ],
        seat: 0,
        phase: Phase.moving,
        throwsLeft: 0,
        pending: const [Yut.do_],
      );
      final r = apply(s, const MoveAction(Yut.do_, 2));
      expect(r.state.teams[1].home, 4);
      expect(r.events.whereType<CapturedEvent>().single.count, 3);
    });
  });

  group('승리', () {
    test('모든 말이 나면 이긴다', () {
      final s = movingState(
        rules: const RuleSet(pieceCount: 2),
        mine: [
          [18, 19]
        ],
        myFinished: 1,
        pending: [Yut.gae],
      );
      final r = apply(s, const MoveAction(Yut.gae, 19));
      expect(r.state.winner, 0);
      expect(r.state.phase, Phase.finished);
      expect(r.events.last, isA<WonEvent>());
      expect(() => apply(r.state, thrown(Yut.do_)),
          throwsA(isA<IllegalActionError>()));
    });
  });

  group('무작위 대국', () {
    for (final seats in [
      [0, 1],
      [0, 1, 2],
      [0, 1, 2, 3],
      [0, 1, 0, 1],
    ]) {
      test('자리 $seats: 2,000판이 모두 끝나고 말 개수가 맞는다', () {
        final random = Random(seats.length * 7 + seats.last);
        for (var game = 0; game < 2000; game++) {
          final rules = RuleSet(
            pieceCount: 1 + random.nextInt(4),
            backDo: random.nextBool(),
            backDoWithoutPiece: BackDoWithoutPiece.values[random.nextInt(2)],
            nak: random.nextBool(),
            stackCaptureBonus: random.nextBool(),
          );
          final thrower = YutThrower(rules, random);
          var s = GameState.initial(rules: rules, seatTeams: seats);
          var actions = 0;
          while (s.phase != Phase.finished) {
            if (s.phase == Phase.throwing) {
              s = apply(s, ThrowAction(thrower.throwSticks())).state;
            } else {
              final moves = legalMoves(s);
              expect(moves, isNotEmpty, reason: '움직일 차례인데 둘 수가 없다');
              s = apply(s, MoveAction.of(moves[random.nextInt(moves.length)]))
                  .state;
            }
            for (final t in s.teams) {
              expect(t.home + t.finished + t.onBoard, rules.pieceCount);
              expect(
                  t.stacks.map((e) => e.node).toSet().length, t.stacks.length);
              for (final st in t.stacks) {
                expect(st.node, inInclusiveRange(0, Board.nodeCount - 1));
              }
            }
            expect(++actions, lessThan(20000), reason: '대국이 끝나지 않는다');
          }
          expect(s.winner, isNotNull);
        }
      });
    }
  });

  group('확률', () {
    test('공개한 확률표의 합은 1이다', () {
      for (final rules in [
        const RuleSet(),
        const RuleSet(backDo: false),
        const RuleSet(nak: true)
      ]) {
        final sum = throwProbabilities(rules).values.fold(0.0, (a, b) => a + b);
        expect(sum, closeTo(1, 1e-9));
      }
    });

    test('20만 번 던지면 확률표와 맞는다', () {
      const rules = RuleSet(nak: true);
      final thrower = YutThrower(rules, Random(42));
      final counts = <Yut?, int>{};
      const n = 200000;
      for (var i = 0; i < n; i++) {
        final o = thrower.throwSticks();
        counts[o.result] = (counts[o.result] ?? 0) + 1;
      }
      throwProbabilities(rules).forEach((result, p) {
        expect((counts[result] ?? 0) / n, closeTo(p, 0.005),
            reason: result?.label ?? '낙');
      });
    });
  });
}
