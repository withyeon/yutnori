import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:yut_engine/yut_engine.dart';

void main() {
  test('대국 내내 상태와 행동이 JSON을 거쳐도 그대로다', () {
    final random = Random(3);
    for (var game = 0; game < 200; game++) {
      final rules = RuleSet(
        pieceCount: 1 + random.nextInt(4),
        backDo: random.nextBool(),
        backDoWithoutPiece: BackDoWithoutPiece.values[random.nextInt(2)],
        nak: random.nextBool(),
        stackCaptureBonus: random.nextBool(),
        turnSeconds: random.nextInt(60),
      );
      final thrower = YutThrower(rules, random);
      var s = GameState.initial(rules: rules, seatTeams: const [0, 1, 0, 1]);
      while (s.phase != Phase.finished) {
        final GameAction action = s.phase == Phase.throwing
            ? ThrowAction(thrower.throwSticks())
            : MoveAction.of(
                legalMoves(s)[random.nextInt(legalMoves(s).length)]);
        // 문자열로 바꿨다가 되돌린 행동과 상태로 계속 둔다.
        final wiredAction = decodeAction(
          jsonDecode(jsonEncode(encodeAction(action))) as Map<String, dynamic>,
        );
        final next = apply(s, wiredAction).state;
        final text = jsonEncode(encodeState(next));
        s = decodeState(jsonDecode(text) as Map<String, dynamic>);
        expect(jsonEncode(encodeState(s)), text);
      }
      expect(s.winner, isNotNull);
    }
  });
}
