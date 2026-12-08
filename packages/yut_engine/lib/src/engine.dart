import 'board.dart';
import 'rules.dart';
import 'state.dart';
import 'throw.dart';
import 'yut.dart';

/// 둘 수 있는 수 하나.
class MoveOption {
  MoveOption({
    required this.result,
    required this.fromNode,
    required List<int> path,
    required this.finishes,
    required this.captures,
    required this.joins,
    required this.count,
  }) : path = List.unmodifiable(path);

  /// 쓰는 윷 결과.
  final Yut result;

  /// 움직일 묶음이 있는 칸. 새 말을 올리면 null.
  final int? fromNode;

  /// 밟고 가는 칸들. 출발 칸은 빼고 도착 칸까지. 나면 참먹이에서 끝난다.
  final List<int> path;

  /// 이 수로 말이 난다.
  final bool finishes;

  /// 도착 칸의 상대 말을 잡는다.
  final bool captures;

  /// 도착 칸의 우리 말과 업는다.
  final bool joins;

  /// 움직이는 말 개수.
  final int count;

  /// 도착 칸. 나면 [Board.finished].
  int get toNode => finishes ? Board.finished : path.last;

  bool get fromHome => fromNode == null;
}

/// 엔진에 넣는 행동.
sealed class GameAction {
  const GameAction();
}

/// 윷을 던졌다. 결과는 밖에서(기기 난수나 서버) 정해서 넣는다.
class ThrowAction extends GameAction {
  const ThrowAction(this.outcome);
  final ThrowOutcome outcome;
}

/// [result]를 [fromNode]의 묶음에 쓴다. 새 말이면 [fromNode]는 null.
class MoveAction extends GameAction {
  const MoveAction(this.result, this.fromNode);
  MoveAction.of(MoveOption option) : this(option.result, option.fromNode);
  final Yut result;
  final int? fromNode;
}

/// 행동 하나로 일어난 일. 화면 연출과 기록에 쓴다.
sealed class GameEvent {
  const GameEvent();
}

class ThrownEvent extends GameEvent {
  const ThrownEvent(this.seat, this.outcome);
  final int seat;
  final ThrowOutcome outcome;
}

class MovedEvent extends GameEvent {
  const MovedEvent(this.team, this.option);
  final int team;
  final MoveOption option;
}

class CapturedEvent extends GameEvent {
  const CapturedEvent(
      {required this.byTeam,
      required this.team,
      required this.node,
      required this.count});
  final int byTeam;
  final int team;
  final int node;
  final int count;
}

class ExtraThrowEvent extends GameEvent {
  const ExtraThrowEvent(this.seat);
  final int seat;
}

/// 쓸 수 있는 말이 없어 버려진 결과.
class DiscardedEvent extends GameEvent {
  const DiscardedEvent(this.results);
  final List<Yut> results;
}

class TurnChangedEvent extends GameEvent {
  const TurnChangedEvent(this.seat);
  final int seat;
}

class WonEvent extends GameEvent {
  const WonEvent(this.team);
  final int team;
}

class ApplyResult {
  ApplyResult(this.state, List<GameEvent> events)
      : events = List.unmodifiable(events);
  final GameState state;
  final List<GameEvent> events;
}

/// 규칙에 어긋난 행동.
class IllegalActionError extends StateError {
  IllegalActionError(super.message);
}

/// 지금 둘 수 있는 모든 수. 움직일 차례가 아니면 빈 목록.
List<MoveOption> legalMoves(GameState state) {
  if (state.phase != Phase.moving) return const [];
  return _movesFor(state);
}

List<MoveOption> _movesFor(GameState state) {
  final options = <MoveOption>[];
  final team = state.current;
  for (final result in state.pending.toSet()) {
    if (result.isBack) {
      for (final stack in team.stacks) {
        options.add(_backOption(state, stack));
      }
      if (team.stacks.isEmpty &&
          team.home > 0 &&
          state.rules.backDoWithoutPiece == BackDoWithoutPiece.asDo) {
        options.add(_forwardOption(state, result, null, 1));
      }
      continue;
    }
    if (team.home > 0) {
      options.add(_forwardOption(state, result, null, result.steps));
    }
    for (final stack in team.stacks) {
      options.add(_forwardOption(state, result, stack, result.steps));
    }
  }
  return options;
}

MoveOption _forwardOption(
    GameState state, Yut result, PieceStack? stack, int steps) {
  final path = <int>[];
  var finishes = false;
  var node = stack?.node ?? Board.start;
  int? prev;
  for (var i = 0; i < steps; i++) {
    // 새 말은 참먹이에서 나와 첫 칸으로 간다. 판 위 말이 참먹이를 떠나면 난다.
    final next = (stack == null && i == 0)
        ? 1
        : Board.next(node, firstStep: i == 0, prev: prev);
    if (next == Board.finished) {
      finishes = true;
      break;
    }
    prev = node;
    node = next;
    path.add(node);
  }
  return _option(state, result, stack, path, finishes);
}

MoveOption _backOption(GameState state, PieceStack stack) {
  final trail = stack.trail;
  final to = trail.length >= 2
      ? trail[trail.length - 2]
      : Board.defaultPrevious(stack.node);
  return _option(state, Yut.backDo, stack, [to], false);
}

MoveOption _option(GameState state, Yut result, PieceStack? stack,
    List<int> path, bool finishes) {
  var captures = false;
  var joins = false;
  if (!finishes) {
    final to = path.last;
    joins = state.current.stackAt(to) != null;
    for (var t = 0; t < state.teamCount; t++) {
      if (t != state.team && state.teams[t].stackAt(to) != null) {
        captures = true;
      }
    }
  }
  return MoveOption(
    result: result,
    fromNode: stack?.node,
    path: path,
    finishes: finishes,
    captures: captures,
    joins: joins,
    count: stack?.count ?? 1,
  );
}

/// [action]을 적용한 새 상태와 그 사이 일어난 일을 돌려준다.
/// 규칙에 어긋나면 [IllegalActionError]를 던진다.
ApplyResult apply(GameState state, GameAction action) {
  return switch (action) {
    ThrowAction() => _applyThrow(state, action),
    MoveAction() => _applyMove(state, action),
  };
}

ApplyResult _applyThrow(GameState state, ThrowAction action) {
  if (state.phase != Phase.throwing) {
    throw IllegalActionError('지금은 윷을 던질 차례가 아니다');
  }
  final events = <GameEvent>[ThrownEvent(state.seat, action.outcome)];
  var result = action.outcome.result;
  if (result == Yut.backDo && !state.rules.backDo) result = Yut.do_;

  var throwsLeft = state.throwsLeft - 1;
  final pending = [...state.pending];
  if (result != null) {
    pending.add(result);
    if (result.grantsExtraThrow) {
      throwsLeft++;
      events.add(ExtraThrowEvent(state.seat));
    }
  }
  final next = state.copyWith(throwsLeft: throwsLeft, pending: pending);
  return ApplyResult(_settle(next, events), events);
}

ApplyResult _applyMove(GameState state, MoveAction action) {
  if (state.phase != Phase.moving) {
    throw IllegalActionError('지금은 말을 움직일 차례가 아니다');
  }
  MoveOption? option;
  for (final o in _movesFor(state)) {
    if (o.result == action.result && o.fromNode == action.fromNode) option = o;
  }
  if (option == null) {
    throw IllegalActionError(
        '둘 수 없는 수: ${action.result.label}, 칸 ${action.fromNode}');
  }

  final events = <GameEvent>[MovedEvent(state.team, option)];
  final teams = [...state.teams];
  final me = state.current;
  final moving = option.fromHome ? null : me.stackAt(option.fromNode!)!;
  final count = option.count;

  var home = me.home - (option.fromHome ? 1 : 0);
  var finished = me.finished;
  final stacks = [
    for (final s in me.stacks)
      if (s != moving) s,
  ];
  var captured = false;

  if (option.finishes) {
    finished += count;
  } else {
    final to = option.toNode;
    // 빽도는 지나온 길을 한 칸 줄이고, 앞으로 가면 밟은 칸을 잇는다.
    final List<int> trail;
    if (option.result.isBack && !option.fromHome) {
      final old = moving!.trail;
      trail = old.length >= 2 ? old.sublist(0, old.length - 1) : [to];
    } else {
      trail = [...?moving?.trail, ...option.path];
    }
    final mine = me.stackAt(to);
    if (mine != null) stacks.remove(mine);
    stacks.add(PieceStack(trail: trail, count: count + (mine?.count ?? 0)));

    for (var t = 0; t < teams.length; t++) {
      if (t == state.team) continue;
      final victim = teams[t].stackAt(to);
      if (victim == null) continue;
      captured = true;
      teams[t] = TeamState(
        home: teams[t].home + victim.count,
        finished: teams[t].finished,
        stacks: [
          for (final s in teams[t].stacks)
            if (s != victim) s,
        ],
      );
      events.add(CapturedEvent(
          byTeam: state.team, team: t, node: to, count: victim.count));
    }
  }
  teams[state.team] = TeamState(home: home, finished: finished, stacks: stacks);

  final pending = [...state.pending]..remove(option.result);
  var throwsLeft = state.throwsLeft;
  if (captured &&
      (!option.result.grantsExtraThrow || state.rules.stackCaptureBonus)) {
    throwsLeft++;
    events.add(ExtraThrowEvent(state.seat));
  }

  var next =
      state.copyWith(teams: teams, pending: pending, throwsLeft: throwsLeft);
  if (finished == state.rules.pieceCount) {
    events.add(WonEvent(state.team));
    next = next.copyWith(
        phase: Phase.finished,
        winner: state.team,
        pending: const [],
        throwsLeft: 0);
    return ApplyResult(next, events);
  }
  return ApplyResult(_settle(next, events), events);
}

/// 던질 차례인지, 움직일 차례인지, 턴을 넘길지 정한다.
GameState _settle(GameState state, List<GameEvent> events) {
  if (state.throwsLeft > 0) return state.copyWith(phase: Phase.throwing);
  if (state.pending.isNotEmpty) {
    if (_movesFor(state).isNotEmpty) return state.copyWith(phase: Phase.moving);
    events.add(DiscardedEvent(List.unmodifiable(state.pending)));
  }
  final seat = (state.seat + 1) % state.seatTeams.length;
  events.add(TurnChangedEvent(seat));
  return state.copyWith(
      seat: seat, phase: Phase.throwing, throwsLeft: 1, pending: const []);
}
