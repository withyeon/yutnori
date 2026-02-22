import '../models/game_state.dart';
import '../models/yut_result.dart';
import '../services/firebase_service.dart';

/// 게임 상태 읽기/쓰기 (윷 던지기 결과 반영, 말 이동, 턴 전환, 승자 기록)
class GameRepository {
  final FirebaseService _firebase = FirebaseService();

  Stream<GameState?> watchGame(String roomId) => _firebase.watchGame(roomId);

  Future<void> updateState(
    String roomId, {
    List<TeamPieces>? allPieces,
    TurnInfo? currentTurn,
    YutResult? lastYutResult,
    String? winnerUid,
  }) =>
      _firebase.updateGameState(
        roomId,
        allPieces: allPieces,
        currentTurn: currentTurn,
        lastYutResult: lastYutResult,
        winnerUid: winnerUid,
      );
}
