import 'dart:math';

import 'board.dart';
import 'engine.dart';
import 'state.dart';
import 'throw.dart';

/// AI 난이도.
enum AiLevel {
  /// 둘 수 있는 수 가운데 아무거나 둔다.
  easy('쉬움'),

  /// 한 수 뒤의 판세가 가장 좋은 수를 둔다.
  normal('보통'),

  /// 이번 턴에 쓸 결과의 순서와 상대의 다음 던지기까지 따져 본다.
  hard('어려움');

  const AiLevel(this.label);
  final String label;
}

/// 판 위 말이 [node]에서 나기까지 가야 하는 칸 수. 지금 서 있는 칸에서
/// 출발하므로 모서리와 방에서는 지름길로 센다.
int remainingSteps(int node) {
  var steps = 0;
  var current = node;
  int? prev;
  while (true) {
    final next = Board.next(current, firstStep: steps == 0, prev: prev);
    steps++;
    if (next == Board.finished) return steps;
    prev = current;
    current = next;
  }
}

/// 집에 있는 말이 나기까지 가야 하는 칸 수.
const int stepsFromHome = 21;

const double _finishedValue = stepsFromHome + 5.0;
const double _winValue = 1e6;

/// 상대가 다음 한 번의 던지기로 [node]에 올 확률을 팀별로 구해 둔 표.
class _Threats {
  _Threats(GameState state) {
    final chances = throwProbabilities(state.rules);
    for (var t = 0; t < state.teamCount; t++) {
      final seat = state.seatTeams.indexOf(t);
      final byNode = <int, double>{};
      for (final entry in chances.entries) {
        final result = entry.key;
        if (result == null) continue;
        final probe = GameState(
          rules: state.rules,
          seatTeams: state.seatTeams,
          teams: state.teams,
          seat: seat,
          phase: Phase.moving,
          throwsLeft: 0,
          pending: [result],
        );
        final reached = <int>{};
        for (final option in legalMoves(probe)) {
          if (!option.finishes) reached.add(option.toNode);
        }
        for (final node in reached) {
          byNode[node] = (byNode[node] ?? 0) + entry.value;
        }
      }
      _reach.add(byNode);
    }
  }

  final List<Map<int, double>> _reach = [];

  /// [team]의 말이 [node]에 있을 때 다른 팀에게 잡힐 확률(어림값).
  double against(int team, int node) {
    var safe = 1.0;
    for (var t = 0; t < _reach.length; t++) {
      if (t == team) continue;
      safe *= 1 - (_reach[t][node] ?? 0);
    }
    return 1 - safe;
  }
}

double _teamScore(GameState state, int team, _Threats threats) {
  final me = state.teams[team];
  var score = me.finished * _finishedValue;
  for (final stack in me.stacks) {
    final progress = (stepsFromHome - remainingSteps(stack.node)).toDouble();
    // 업은 말은 한 번에 같이 가니 조금 더 쳐 주고, 잡히면 그만큼 다 잃는다.
    final worth = stack.count * progress + (stack.count - 1) * 1.5;
    final risk = threats.against(team, stack.node);
    score += worth - risk * (worth + 2.0 * stack.count);
  }
  return score;
}

/// [team]에게 지금 판세가 얼마나 좋은지. 클수록 좋다.
double evaluate(GameState state, int team) {
  if (state.winner != null) {
    return state.winner == team ? _winValue : -_winValue;
  }
  final threats = _Threats(state);
  var best = double.negativeInfinity;
  for (var t = 0; t < state.teamCount; t++) {
    if (t == team) continue;
    best = max(best, _teamScore(state, t, threats));
  }
  return _teamScore(state, team, threats) - best;
}

/// 지금 차례인 팀이 둘 수를 고른다. 움직일 차례가 아니면 [StateError].
MoveAction chooseMove(GameState state, AiLevel level, {Random? random}) {
  final options = legalMoves(state);
  if (options.isEmpty) throw StateError('둘 수 있는 수가 없다');
  if (options.length == 1) return MoveAction.of(options.single);
  final rng = random ?? Random();
  if (level == AiLevel.easy) {
    return MoveAction.of(options[rng.nextInt(options.length)]);
  }

  final team = state.team;
  MoveOption? best;
  var bestValue = double.negativeInfinity;
  for (final option in options) {
    final after = apply(state, MoveAction.of(option)).state;
    final value = level == AiLevel.hard
        ? _lookAhead(after, team, 0)
        : _afterMove(after, team);
    // 값이 같으면 아주 조금 섞어서 늘 같은 수만 두지 않게 한다.
    final jittered = value + rng.nextDouble() * 1e-3;
    if (jittered > bestValue) {
      bestValue = jittered;
      best = option;
    }
  }
  return MoveAction.of(best!);
}

/// 한 번 더 던질 기회의 값. 평균 걸음 수에 잡을 기회를 조금 얹은 어림값.
const double _extraThrowValue = 4.0;

double _afterMove(GameState after, int team) {
  if (after.winner == team) return _winValue;
  final bonus = (after.team == team && after.phase == Phase.throwing)
      ? _extraThrowValue * after.throwsLeft
      : 0.0;
  return evaluate(after, team) + bonus;
}

double _lookAhead(GameState state, int team, int depth) {
  if (state.winner != null) {
    return state.winner == team ? _winValue : -_winValue;
  }
  if (state.team == team) {
    if (state.phase == Phase.moving && depth < 4) {
      // 이번 턴에 남은 결과를 어떤 순서로 쓸지 끝까지 따져 본다.
      var best = double.negativeInfinity;
      for (final option in legalMoves(state)) {
        final next = apply(state, MoveAction.of(option)).state;
        best = max(best, _lookAhead(next, team, depth + 1));
      }
      return best;
    }
    return _afterMove(state, team);
  }
  return _afterOpponentThrow(state, team);
}

/// 다음 상대가 한 번 던져 자기에게 가장 좋은 수를 둔 뒤의 기대 판세.
double _afterOpponentThrow(GameState state, int team) {
  final still = evaluate(state, team);
  if (state.phase != Phase.throwing) return still;
  final opponent = state.team;
  var total = 0.0;
  for (final entry in throwProbabilities(state.rules).entries) {
    final result = entry.key;
    if (result == null) {
      total += entry.value * still;
      continue;
    }
    final probe =
        state.copyWith(phase: Phase.moving, throwsLeft: 0, pending: [result]);
    var theirBest = double.negativeInfinity;
    var mine = still;
    for (final option in legalMoves(probe)) {
      final next = apply(probe, MoveAction.of(option)).state;
      final theirs =
          evaluate(next, opponent) + (option.captures ? _extraThrowValue : 0);
      if (theirs > theirBest) {
        theirBest = theirs;
        mine = evaluate(next, team) - (option.captures ? _extraThrowValue : 0);
      }
    }
    total += entry.value * mine;
  }
  return total;
}
