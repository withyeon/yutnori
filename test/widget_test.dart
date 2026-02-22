import 'package:flutter_test/flutter_test.dart';
import 'package:yutnori/core/constants.dart';
import 'package:yutnori/features/game/logic/board_graph.dart';
import 'package:yutnori/features/game/logic/yut_engine.dart';

void main() {
  test('BoardGraph node count', () {
    expect(BoardGraph.nodeCount, 29);
    expect(BoardGraph.nextNodes.length, 29);
  });

  test('YutEngine movePiece forward', () {
    expect(YutEngine.movePiece(0, 1), 1);
    expect(YutEngine.movePiece(0, 5), 5);
  });

  test('YutEngine backDo from start', () {
    expect(YutEngine.movePiece(0, -1), BoardGraph.backDoStartToNode);
  });

  test('AppConstants', () {
    expect(AppConstants.turnTimeoutSeconds, 15);
    expect(AppConstants.boardNodeCount, 29);
  });
}
