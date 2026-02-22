import 'dart:math';
import '../../../../core/constants.dart';
import '../../../../data/models/game_state.dart';
import '../../../../data/models/yut_result.dart';
import 'board_graph.dart';

/// 정석 윷 던지기 확률 및 이동 로직
/// - 4개 윷가락 독립: 배 60%, 등 40%
/// - 1개는 빽도 특수 윷가락
/// - 업기, 잡기, 추가 기회, 빽도 특수 룰 적용

class YutEngine {
  static final Random _random = Random();

  /// 4개 윷가락을 던져 결과 반환 (가중치: 배 60%, 등 40%)
  /// 빽도: 1개가 배이고 그 1개가 특수 윷가락일 때
  static YutResult throwYut() {
    const flatProb = AppConstants.yutFlatProbability;
    final sticks = List<bool>.generate(4, (_) => _random.nextDouble() < flatProb);
    final flatCount = sticks.where((s) => s).length;

    YutResultType type;
    if (flatCount == 0) {
      type = YutResultType.mo;
    } else if (flatCount == 1) {
      if (sticks[AppConstants.backDoStickIndex]) {
        type = YutResultType.backDo;
      } else {
        type = YutResultType.do_;
      }
    } else if (flatCount == 2) {
      type = YutResultType.geol;
    } else if (flatCount == 3) {
      type = YutResultType.gul;
    } else {
      type = YutResultType.yut;
    }
    return YutResult(type: type, sticks: sticks);
  }

  /// 말 한 개를 step만큼 이동 (직진 경로, 분기 시 [0] 선택)
  static int movePiece(int fromNode, int step) {
    if (step < 0) {
      return _moveBackDo(fromNode);
    }
    if (step == 0) return fromNode;
    int cur = fromNode;
    for (int i = 0; i < step; i++) {
      final nextList = BoardGraph.nextNodes[cur];
      if (nextList.isEmpty) return cur;
      cur = nextList.first;
    }
    return cur;
  }

  /// 빽도: 시작(0)이면 출구 직전(27)으로, 아니면 -1칸(뒤로)
  static int _moveBackDo(int fromNode) {
    if (fromNode == BoardGraph.startNode) {
      return BoardGraph.backDoStartToNode;
    }
    return _moveBackOne(fromNode);
  }

  /// 한 칸 뒤로 (직진 경로 역방향)
  static int _moveBackOne(int node) {
    if (node <= 0) return 0;
    final prev = BoardGraph.prevNode[node];
    return prev < 0 ? 0 : prev;
  }

  /// 도착 노드에 같은 팀 말이 있으면 업기(같이 이동). 반환: 이동할 말 인덱스 리스트
  static List<int> getStackedPieceIndices(TeamPieces team, int targetNode) {
    final indices = <int>[];
    for (int i = 0; i < team.pieces.length; i++) {
      final p = team.pieces[i];
      if (!p.isFinished && p.nodeIndex == targetNode) indices.add(i);
    }
    return indices;
  }

  /// 도착 노드에 상대 말이 있으면 잡기(상대 말을 0으로 보냄). 반환: 잡힌 팀 인덱스, 말 인덱스
  static List<({int teamIndex, int pieceIndex})> getCapturedPieces(
    List<TeamPieces> allPieces,
    int currentTeamIndex,
    int targetNode,
  ) {
    final captured = <({int teamIndex, int pieceIndex})>[];
    for (int t = 0; t < allPieces.length; t++) {
      if (t == currentTeamIndex) continue;
      final team = allPieces[t];
      for (int i = 0; i < team.pieces.length; i++) {
        final p = team.pieces[i];
        if (!p.isFinished && p.nodeIndex == targetNode) {
          captured.add((teamIndex: t, pieceIndex: i));
        }
      }
    }
    return captured;
  }
}
