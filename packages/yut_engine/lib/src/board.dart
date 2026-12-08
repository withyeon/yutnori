/// 윷판. 바깥 20칸(0~19)과 안쪽 9칸(20~28), 모두 29칸.
///
/// ```
/// 10 ─ 9 ─ 8 ─ 7 ─ 6 ─ 5        5  = 모
///  │ 25             20 │        10 = 뒷모
/// 11    26       21    4        15 = 찌모
/// 12        22         3        22 = 방(중앙)
/// 13    23       27    2        0  = 참먹이(출발·도착)
/// 14 24             28 1
/// 15 ─ 16 ─ 17 ─ 18 ─ 19 ─ 0
/// ```
///
/// 말은 0에서 나와 1 → 2 … 시계 반대 방향으로 돈다.
/// 지름길은 5 → 20 → 21 → 22 → 23 → 24 → 15 와 10 → 25 → 26 → 22 → 27 → 28 → 0.
abstract final class Board {
  static const int nodeCount = 29;

  /// 참먹이. 출발점이자 도착점.
  static const int start = 0;
  static const int mo = 5;
  static const int dwitMo = 10;
  static const int jjiMo = 15;
  static const int center = 22;

  /// [next]가 돌려주는 값으로, 판을 벗어나 났음을 뜻한다.
  static const int finished = -1;

  /// [node]에서 앞으로 한 칸 간 곳.
  ///
  /// [firstStep]은 이번 이동을 [node]에서 시작하는지를 뜻한다. 모서리와 방에서는
  /// 그 칸에 멈춰 있다가 출발할 때만 지름길로 든다. [prev]는 이번 이동 중 바로
  /// 앞에 밟은 칸으로, 방을 지나칠 때 어느 대각선을 타고 왔는지 가리는 데 쓴다.
  static int next(int node, {required bool firstStep, int? prev}) {
    switch (node) {
      case start:
        return finished;
      case mo:
        return firstStep ? 20 : 6;
      case dwitMo:
        return firstStep ? 25 : 11;
      case center:
        if (firstStep) return 27;
        return prev == 21 ? 23 : 27;
      case 19:
      case 28:
        return start;
      case 24:
        return jjiMo;
      case 21:
      case 26:
        return center;
      default:
        return node + 1;
    }
  }

  /// 지나온 길을 모를 때 [node]의 한 칸 뒤.
  static int defaultPrevious(int node) {
    switch (node) {
      case start:
        return 19;
      case 20:
        return mo;
      case 25:
        return dwitMo;
      case 27:
        return center;
      default:
        return node - 1;
    }
  }

  /// 화면에 그릴 때 쓰는 칸의 위치. 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1).
  static (double, double) position(int node) {
    assert(node >= 0 && node < nodeCount);
    if (node == 0) return (1, 1);
    if (node <= 5) return (1, 1 - node / 5);
    if (node <= 10) return (1 - (node - 5) / 5, 0);
    if (node <= 15) return (0, (node - 10) / 5);
    if (node <= 19) return ((node - 15) / 5, 1);
    const sixth = 1 / 6;
    return switch (node) {
      20 => (5 * sixth, 1 * sixth),
      21 => (4 * sixth, 2 * sixth),
      22 => (0.5, 0.5),
      23 => (2 * sixth, 4 * sixth),
      24 => (1 * sixth, 5 * sixth),
      25 => (1 * sixth, 1 * sixth),
      26 => (2 * sixth, 2 * sixth),
      27 => (4 * sixth, 4 * sixth),
      _ => (5 * sixth, 5 * sixth),
    };
  }

  /// 큰 칸(모서리와 방).
  static bool isCorner(int node) =>
      node == start ||
      node == mo ||
      node == dwitMo ||
      node == jjiMo ||
      node == center;

  /// 판에 그을 선. 이웃한 칸의 쌍.
  static const List<(int, int)> edges = [
    (0, 1),
    (1, 2),
    (2, 3),
    (3, 4),
    (4, 5),
    (5, 6),
    (6, 7),
    (7, 8),
    (8, 9),
    (9, 10),
    (10, 11),
    (11, 12),
    (12, 13),
    (13, 14),
    (14, 15),
    (15, 16),
    (16, 17),
    (17, 18),
    (18, 19),
    (19, 0),
    (5, 20),
    (20, 21),
    (21, 22),
    (22, 23),
    (23, 24),
    (24, 15),
    (10, 25),
    (25, 26),
    (26, 22),
    (22, 27),
    (27, 28),
    (28, 0),
  ];
}
