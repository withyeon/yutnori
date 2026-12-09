import 'dart:math';

import 'package:test/test.dart';
import 'package:yut_engine/yut_engine.dart';

/// [levels]의 AI끼리 한 판 두고 이긴 팀을 돌려준다.
int playGame(List<AiLevel> levels, Random random,
    {RuleSet rules = const RuleSet()}) {
  final thrower = YutThrower(rules, random);
  var s = GameState.initial(
      rules: rules, seatTeams: [for (var i = 0; i < levels.length; i++) i]);
  var guard = 0;
  while (s.phase != Phase.finished) {
    if (s.phase == Phase.throwing) {
      s = apply(s, ThrowAction(thrower.throwSticks())).state;
    } else {
      s = apply(s, chooseMove(s, levels[s.team], random: random)).state;
    }
    if (++guard > 20000) fail('대국이 끝나지 않는다');
  }
  return s.winner!;
}

/// 0번 자리 AI의 승률. 선후를 번갈아 가며 둔다.
double winRate(AiLevel a, AiLevel b, int games, int seed) {
  final random = Random(seed);
  var wins = 0;
  for (var g = 0; g < games; g++) {
    final aFirst = g.isEven;
    final winner = playGame(aFirst ? [a, b] : [b, a], random);
    if ((winner == 0) == aFirst) wins++;
  }
  return wins / games;
}

void main() {
  test('나기까지 남은 칸 수', () {
    expect(remainingSteps(1), 20);
    expect(remainingSteps(Board.mo), 12);
    expect(remainingSteps(Board.dwitMo), 7);
    expect(remainingSteps(Board.center), 4);
    expect(remainingSteps(Board.jjiMo), 6);
    expect(remainingSteps(Board.start), 1);
  });

  test('보통 이상은 잡을 수 있으면 잡는다', () {
    final s = GameState(
      rules: const RuleSet(),
      seatTeams: const [0, 1],
      teams: [
        TeamState(home: 3, finished: 0, stacks: [
          PieceStack(trail: const [1, 2], count: 1)
        ]),
        TeamState(home: 3, finished: 0, stacks: [
          PieceStack(trail: const [3, 4, 5], count: 1)
        ]),
      ],
      seat: 0,
      phase: Phase.moving,
      throwsLeft: 0,
      pending: const [Yut.geol],
    );
    for (final level in [AiLevel.normal, AiLevel.hard]) {
      final action = chooseMove(s, level, random: Random(1));
      expect(action.fromNode, 2, reason: level.label);
    }
  });

  test('보통 이상은 날 수 있는 말을 내보내 이긴다', () {
    final s = GameState(
      rules: const RuleSet(pieceCount: 2),
      seatTeams: const [0, 1],
      teams: [
        TeamState(home: 0, finished: 1, stacks: [
          PieceStack(trail: const [18, 19], count: 1)
        ]),
        TeamState(home: 2, finished: 0),
      ],
      seat: 0,
      phase: Phase.moving,
      throwsLeft: 0,
      pending: const [Yut.gae],
    );
    for (final level in AiLevel.values) {
      final after = apply(s, chooseMove(s, level, random: Random(1))).state;
      expect(after.winner, 0);
    }
  });

  test('난이도가 높을수록 더 자주 이긴다', () {
    final normalVsEasy = winRate(AiLevel.normal, AiLevel.easy, 300, 11);
    final hardVsEasy = winRate(AiLevel.hard, AiLevel.easy, 300, 12);
    final hardVsNormal = winRate(AiLevel.hard, AiLevel.normal, 400, 13);
    printOnFailure(
        '보통 대 쉬움 $normalVsEasy, 어려움 대 쉬움 $hardVsEasy, 어려움 대 보통 $hardVsNormal');
    expect(normalVsEasy, greaterThan(0.65));
    expect(hardVsEasy, greaterThan(0.7));
    expect(hardVsNormal, greaterThan(0.5));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('3~4팀에서도 끝까지 둔다', () {
    final random = Random(5);
    for (var g = 0; g < 30; g++) {
      playGame([AiLevel.hard, AiLevel.normal, AiLevel.easy], random);
      playGame(
          [AiLevel.hard, AiLevel.hard, AiLevel.normal, AiLevel.easy], random,
          rules: const RuleSet(nak: true, stackCaptureBonus: true));
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
