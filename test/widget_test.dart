import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';
import 'package:yutnori/core/theme.dart';
import 'package:yutnori/features/game/game_screen.dart';
import 'package:yutnori/game/game_controller.dart';
import 'package:yutnori/main.dart';

LocalGameController fastController({int teams = 2, int seed = 1}) {
  return LocalGameController(
    rules: const RuleSet(pieceCount: 2),
    seatTeams: [for (var i = 0; i < teams; i++) i],
    teams: [
      for (var i = 0; i < teams; i++)
        TeamInfo(AppTheme.teamNames[i], AppTheme.teamColors[i]),
    ],
    random: Random(seed),
    throwDuration: Duration.zero,
    stepDuration: Duration.zero,
  );
}

void main() {
  testWidgets('홈에서 설정을 거쳐 게임 화면까지 간다', (tester) async {
    await tester.pumpWidget(const YutnoriApp());
    expect(find.text('윷놀이'), findsOneWidget);

    await tester.tap(find.text('한 기기에서 같이 하기'));
    await tester.pumpAndSettle();
    expect(find.text('팀 수'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('시작'), 200);
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();
    expect(find.text('청팀 차례'), findsOneWidget);
    expect(find.text('윷 던지기'), findsOneWidget);
  });

  testWidgets('던지기 버튼을 누르면 결과가 쌓이거나 턴이 넘어간다', (tester) async {
    final controller = fastController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: GameScreen(create: () => controller),
      ),
    );
    await tester.tap(find.text('윷 던지기'));
    await tester.pumpAndSettle();
    final s = controller.state;
    expect(s.pending.isNotEmpty || s.seat == 1 || s.throwsLeft > 0, isTrue);
  });

  test('컨트롤러로 한 판을 끝까지 둘 수 있다', () async {
    for (var seed = 0; seed < 20; seed++) {
      final c = fastController(teams: 2 + seed % 3, seed: seed);
      final random = Random(seed);
      var guard = 0;
      while (c.state.phase != Phase.finished) {
        if (c.canThrow) {
          await c.throwYut();
        } else {
          final moves = c.moves;
          expect(moves, isNotEmpty);
          await c.move(moves[random.nextInt(moves.length)]);
        }
        expect(c.busy, isFalse);
        expect(c.movingToken, isNull);
        expect(++guard, lessThan(5000));
      }
      expect(c.state.winner, isNotNull);
      expect(c.message, contains('승리'));
      c.dispose();
    }
  });
}
