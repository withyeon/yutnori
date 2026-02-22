import 'yut_result.dart';

/// 게임 상태 (한 방의 윷놀이 진행 상태)
/// 턴 순서, 말 위치, 마지막 윷 결과 등

/// 말 한 개의 위치: 노드 인덱스(0~28), 골인 여부
class PiecePosition {
  final int nodeIndex;
  final bool isFinished;

  const PiecePosition({required this.nodeIndex, this.isFinished = false});
}

/// 팀/플레이어별 말 4개 위치
class TeamPieces {
  final List<PiecePosition> pieces;

  const TeamPieces({required this.pieces});
}

/// 현재 턴 정보
class TurnInfo {
  final int turnIndex;      // 0,1,2,3 (플레이어/팀 순서)
  final String currentUid;  // 던질 유저 uid
  final bool hasExtraThrow; // 윷/모/잡기로 인한 추가 기회
  final DateTime? turnStartedAt; // 턴 시작 시각 (타이머용)

  const TurnInfo({
    required this.turnIndex,
    required this.currentUid,
    this.hasExtraThrow = false,
    this.turnStartedAt,
  });
}

/// 게임 모드에 따른 턴 순서: 개인전 0,1,2,3 / 팀전 A,B,A,B
class GameState {
  final String roomId;
  final String gameMode; // 'individual' | 'team'
  final int playerCount;
  /// 턴 순서로 나열된 uid 리스트 (팀전이면 2명만, 개인전이면 4명)
  final List<String> turnOrder;
  /// 각 팀/플레이어별 말 위치 (팀전: 2팀, 개인전: 4명)
  final List<TeamPieces> allPieces;
  final TurnInfo? currentTurn;
  final YutResult? lastYutResult;
  final String? winnerUid; // null이면 진행 중

  const GameState({
    required this.roomId,
    required this.gameMode,
    required this.playerCount,
    required this.turnOrder,
    required this.allPieces,
    this.currentTurn,
    this.lastYutResult,
    this.winnerUid,
  });

  GameState copyWith({
    List<TeamPieces>? allPieces,
    TurnInfo? currentTurn,
    YutResult? lastYutResult,
    String? winnerUid,
  }) {
    return GameState(
      roomId: roomId,
      gameMode: gameMode,
      playerCount: playerCount,
      turnOrder: turnOrder,
      allPieces: allPieces ?? this.allPieces,
      currentTurn: currentTurn ?? this.currentTurn,
      lastYutResult: lastYutResult ?? this.lastYutResult,
      winnerUid: winnerUid ?? this.winnerUid,
    );
  }
}
