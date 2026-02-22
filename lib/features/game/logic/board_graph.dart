/// 정석 윷판: 29개 노드, 외곽 + 대각선 지름길 + 정중앙 교차
/// 노드 인덱스: 0=시작/출발, 1~19=외곽, 20~27=중앙·지름길, 28=골인
/// 모서리에서만 방향 전환이 가능하도록 next 노드 리스트로 표현

class BoardGraph {
  BoardGraph._();

  /// 노드 개수
  static const int nodeCount = 29;

  /// 시작 노드 (말이 대기하는 곳 = 판 밖)
  static const int startNode = 0;

  /// 골인 노드 (도착)
  static const int goalNode = 28;

  /// 빽도 시 시작점에서 나왔을 때 이동할 노드: 출구 직전 (정중앙에서 골인으로 가는 직전)
  static const int backDoStartToNode = 27;

  /// 각 노드에서 "앞으로 한 칸" 갈 때의 다음 노드들 (일부 노드는 분기)
  /// 인덱스가 노드 번호, 값은 다음 노드 번호(들). 리스트가 2개 이상이면 분기(모서리).
  static const List<List<int>> nextNodes = [
    [1],           // 0: 출발 -> 1
    [2],           // 1
    [3],           // 2
    [4],           // 3
    [5],           // 4
    [6, 22],       // 5: 모서리 - 외곽(6) 또는 지름길(22)
    [7],           // 6
    [8],           // 7
    [9],           // 8
    [10],          // 9
    [11, 25],      // 10: 모서리 - 외곽(11) 또는 지름길(25)
    [12],          // 11
    [13],          // 12
    [14],          // 13
    [15],          // 14
    [16],          // 15
    [17],          // 16
    [18],          // 17
    [19],          // 18
    [20, 28],      // 19: 모서리 - 직진(20) 또는 골인(28)
    [21],          // 20: 중앙 진입
    [22],          // 21
    [23],          // 22
    [24],          // 23
    [25],          // 24
    [26],          // 25
    [27],          // 26
    [28],          // 27: 출구 직전 (빽도 도착지)
    [],            // 28: 골인 (끝)
  ];

  /// 노드 n에서 step만큼 전진했을 때 도착 노드 (분기 시 직진 경로 기준)
  /// 빽도(step<0)는 별도 처리
  static int advance(int fromNode, int step) {
    if (step <= 0) return fromNode;
    int cur = fromNode;
    for (int i = 0; i < step && cur != goalNode; i++) {
      final nextList = nextNodes[cur];
      if (nextList.isEmpty) break;
      cur = nextList.first;
    }
    return cur;
  }

  /// 19번(모서리)에서 골인으로 직행하는지 여부: step이 정확히 1이면 19->28
  static bool goesToGoalFromCorner(int fromNode, int step) {
    if (fromNode != 19 || step != 1) return false;
    return true;
  }

  /// 특정 노드가 "모서리"인지 (방향 전환 가능 지점)
  static bool isCorner(int node) =>
      node <= 19 && nextNodes[node].length > 1;

  /// 직진 경로 기준 "한 칸 뒤" 노드 (빽도 등에서 사용)
  static const List<int> prevNode = [
    -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,
    19, 20, 21, 22, 23, 24, 25, 26, 27,
  ];
}
