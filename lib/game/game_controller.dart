import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:yut_engine/yut_engine.dart';

/// 화면에 보여 줄 팀 정보.
class TeamInfo {
  const TeamInfo(this.name, this.color);
  final String name;
  final Color color;
}

/// 한 칸씩 옮겨 가는 중인 말.
class MovingToken {
  const MovingToken({
    required this.team,
    required this.count,
    required this.node,
    this.hiddenNode,
  });
  final int team;
  final int count;

  /// 지금 그릴 칸.
  final int node;

  /// 움직이는 동안 숨길 출발 칸의 묶음.
  final int? hiddenNode;
}

/// 게임 화면이 보는 창구. 한 기기·AI·온라인이 같은 화면을 쓴다.
abstract class GameController extends ChangeNotifier {
  GameState get state;
  List<TeamInfo> get teams;

  /// 마지막으로 던진 윷. 던질 때마다 [throwSerial]이 하나 오른다.
  ThrowOutcome? get lastThrow;
  int get throwSerial;

  MovingToken? get movingToken;

  /// 연출 중이라 입력을 받지 않는다.
  bool get busy;

  /// 지금 차례를 이 기기에서 사람이 둔다.
  bool get localTurn;

  /// 방금 일어난 일을 알리는 짧은 문구.
  String? get message;

  List<MoveOption> get moves =>
      busy || !localTurn ? const [] : legalMoves(state);
  bool get canThrow => !busy && localTurn && state.phase == Phase.throwing;

  Future<void> throwYut();
  Future<void> move(MoveOption option);
}

/// 한 기기에서 돌려 가며 하는 판.
class LocalGameController extends GameController {
  LocalGameController({
    required RuleSet rules,
    required List<int> seatTeams,
    required this.teams,
    Random? random,
    this.throwDuration = const Duration(milliseconds: 1100),
    this.stepDuration = const Duration(milliseconds: 220),
  }) : _state = GameState.initial(rules: rules, seatTeams: seatTeams),
       _thrower = YutThrower(rules, random);

  @override
  final List<TeamInfo> teams;
  final Duration throwDuration;
  final Duration stepDuration;
  final YutThrower _thrower;

  GameState _state;
  ThrowOutcome? _lastThrow;
  int _throwSerial = 0;
  MovingToken? _token;
  bool _busy = false;
  String? _message;
  bool _disposed = false;

  @override
  GameState get state => _state;
  @override
  ThrowOutcome? get lastThrow => _lastThrow;
  @override
  int get throwSerial => _throwSerial;
  @override
  MovingToken? get movingToken => _token;
  @override
  bool get busy => _busy;
  @override
  bool get localTurn => _state.phase != Phase.finished;
  @override
  String? get message => _message;

  @override
  Future<void> throwYut() async {
    if (!canThrow) return;
    _busy = true;
    _message = null;
    _lastThrow = _thrower.throwSticks();
    _throwSerial++;
    _notify();
    await Future<void>.delayed(throwDuration);
    _commit(apply(_state, ThrowAction(_lastThrow!)));
  }

  @override
  Future<void> move(MoveOption option) async {
    if (busy || state.phase != Phase.moving) return;
    _busy = true;
    _message = null;
    final team = _state.team;
    var node = option.fromNode ?? Board.start;
    _token = MovingToken(
      team: team,
      count: option.count,
      node: node,
      hiddenNode: option.fromNode,
    );
    _notify();
    for (final next in option.path) {
      await Future<void>.delayed(stepDuration);
      node = next;
      _token = MovingToken(
        team: team,
        count: option.count,
        node: node,
        hiddenNode: option.fromNode,
      );
      _notify();
    }
    await Future<void>.delayed(stepDuration);
    _token = null;
    _commit(apply(_state, MoveAction.of(option)));
  }

  void _commit(ApplyResult result) {
    _state = result.state;
    _message = _describe(result.events);
    _busy = false;
    _notify();
  }

  String? _describe(List<GameEvent> events) {
    final parts = <String>[];
    for (final e in events) {
      switch (e) {
        case ThrownEvent(:final outcome) when outcome.isNak:
          parts.add('낙! 이번 던지기는 무효');
        case CapturedEvent(:final team, :final count):
          parts.add('${teams[team].name} 말 ${count > 1 ? '$count개를 ' : ''}잡았다');
        case ExtraThrowEvent():
          parts.add('한 번 더');
        case DiscardedEvent(:final results):
          parts.add(
            '${results.map((r) => r.label).join('·')}: 쓸 수 있는 말이 없어 넘어갑니다',
          );
        case MovedEvent(:final option) when option.finishes:
          parts.add('말 ${option.count > 1 ? '${option.count}개가 ' : ''}났다');
        case MovedEvent(:final option) when option.joins:
          parts.add('업었다');
        case WonEvent(:final team):
          parts.add('${teams[team].name} 승리');
        default:
          break;
      }
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
