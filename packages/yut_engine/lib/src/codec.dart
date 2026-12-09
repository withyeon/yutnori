import 'engine.dart';
import 'rules.dart';
import 'state.dart';
import 'throw.dart';
import 'yut.dart';

/// 서버에 저장하고 기기끼리 주고받기 위한 JSON 변환.
///
/// 값은 문자열·숫자·불리언·목록·맵만 쓴다.

Map<String, dynamic> encodeRules(RuleSet r) => {
      'pieceCount': r.pieceCount,
      'backDo': r.backDo,
      'backDoWithoutPiece': r.backDoWithoutPiece.name,
      'nak': r.nak,
      'nakChance': r.nakChance,
      'stackCaptureBonus': r.stackCaptureBonus,
      'turnSeconds': r.turnSeconds,
    };

RuleSet decodeRules(Map<String, dynamic> j) => RuleSet(
      pieceCount: j['pieceCount'] as int,
      backDo: j['backDo'] as bool,
      backDoWithoutPiece:
          BackDoWithoutPiece.values.byName(j['backDoWithoutPiece'] as String),
      nak: j['nak'] as bool,
      nakChance: (j['nakChance'] as num).toDouble(),
      stackCaptureBonus: j['stackCaptureBonus'] as bool,
      turnSeconds: j['turnSeconds'] as int,
    );

Map<String, dynamic> encodeState(GameState s) => {
      'rules': encodeRules(s.rules),
      'seatTeams': s.seatTeams,
      'teams': [
        for (final t in s.teams)
          {
            'home': t.home,
            'finished': t.finished,
            'stacks': [
              for (final st in t.stacks) {'trail': st.trail, 'count': st.count},
            ],
          },
      ],
      'seat': s.seat,
      'phase': s.phase.name,
      'throwsLeft': s.throwsLeft,
      'pending': [for (final y in s.pending) y.name],
      'winner': s.winner,
    };

GameState decodeState(Map<String, dynamic> j) => GameState(
      rules: decodeRules(Map<String, dynamic>.from(j['rules'] as Map)),
      seatTeams: List<int>.from(j['seatTeams'] as List),
      teams: [
        for (final t in j['teams'] as List)
          TeamState(
            home: (t as Map)['home'] as int,
            finished: t['finished'] as int,
            stacks: [
              for (final st in t['stacks'] as List)
                PieceStack(
                  trail: List<int>.from((st as Map)['trail'] as List),
                  count: st['count'] as int,
                ),
            ],
          ),
      ],
      seat: j['seat'] as int,
      phase: Phase.values.byName(j['phase'] as String),
      throwsLeft: j['throwsLeft'] as int,
      pending: [
        for (final y in j['pending'] as List) Yut.values.byName(y as String)
      ],
      winner: j['winner'] as int?,
    );

Map<String, dynamic> encodeAction(GameAction a) => switch (a) {
      ThrowAction(:final outcome) => {
          'type': 'throw',
          'result': outcome.result?.name,
          'flats': outcome.flats,
        },
      MoveAction(:final result, :final fromNode) => {
          'type': 'move',
          'result': result.name,
          'fromNode': fromNode,
        },
    };

GameAction decodeAction(Map<String, dynamic> j) {
  final result = j['result'] as String?;
  if (j['type'] == 'throw') {
    return ThrowAction(
      ThrowOutcome(
        result: result == null ? null : Yut.values.byName(result),
        flats: List<bool>.from(j['flats'] as List),
      ),
    );
  }
  return MoveAction(Yut.values.byName(result!), j['fromNode'] as int?);
}
