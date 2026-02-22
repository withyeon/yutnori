/// 게임 전역 상수 정의
/// - 윷판 노드 수, 턴 제한 시간, 방 인원 등

class AppConstants {
  AppConstants._();

  /// 턴당 제한 시간(초). 초과 시 AI가 자동으로 윷을 던지고 말을 랜덤 이동
  static const int turnTimeoutSeconds = 15;

  /// 윷판 노드 개수 (정석 경로)
  static const int boardNodeCount = 29;

  /// 한 팀/한 사람당 말 개수
  static const int piecesPerPlayer = 4;

  /// 방 최소/최대 인원
  static const int roomMinPlayers = 2;
  static const int roomMaxPlayers = 4;

  /// 윷가락 확률: 평평한 면(배) = 60%, 둥근 면(등) = 40%
  static const double yutFlatProbability = 0.6;
  static const double yutRoundProbability = 0.4;

  /// 빽도 특수 윷가락 인덱스 (0~3 중 하나)
  static const int backDoStickIndex = 0;
}
