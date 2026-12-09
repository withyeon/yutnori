import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';
import 'package:yutnori/core/theme.dart';
import 'package:yutnori/features/game/game_screen.dart';
import 'package:yutnori/game/game_controller.dart';
import 'package:yutnori/main.dart';

LocalGameController fastController({
  int teams = 2,
  int seed = 1,
  Map<int, AiLevel> aiSeats = const {},
}) {
  return LocalGameController(
    rules: const RuleSet(pieceCount: 2),
    seatTeams: [for (var i = 0; i < teams; i++) i],
    teams: [
      for (var i = 0; i < teams; i++)
        TeamInfo(AppTheme.teamNames[i], AppTheme.teamColors[i]),
    ],
    aiSeats: aiSeats,
    random: Random(seed),
    aiDelay: Duration.zero,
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

  testWidgets('AI 대전 설정에서 난이도를 고르고 시작한다', (tester) async {
    await tester.pumpWidget(const YutnoriApp());
    await tester.tap(find.text('AI와 대전'));
    await tester.pumpAndSettle();
    expect(find.text('난이도'), findsOneWidget);
    await tester.tap(find.text('어려움'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('시작'), 200);
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();
    expect(find.text('청팀 차례'), findsOneWidget);
    expect(find.text('홍팀 AI'), findsOneWidget);
  });

  test('AI 자리는 스스로 두고 사람 차례에서 멈춘다', () async {
    for (final level in AiLevel.values) {
      final c = fastController(
        teams: 3,
        seed: level.index,
        aiSeats: {1: level, 2: level},
      );
      final random = Random(level.index);
      var guard = 0;
      while (c.state.phase != Phase.finished) {
        if (c.canThrow) {
          expect(c.state.seat, 0);
          await c.throwYut();
        } else if (c.moves.isNotEmpty) {
          expect(c.state.seat, 0);
          await c.move(c.moves[random.nextInt(c.moves.length)]);
        } else {
          // AI 차례에는 사람 입력이 막혀 있어야 한다.
          final seat = c.state.seat;
          await c.throwYut();
          expect(c.state.seat == seat || c.busy || c.state.seat != 0, isTrue);
          await Future<void>.delayed(Duration.zero);
        }
        expect(++guard, lessThan(200000));
      }
      expect(c.state.winner, isNotNull);
      c.dispose();
    }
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
