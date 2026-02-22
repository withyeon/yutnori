import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/models/game_state.dart';
import '../data/models/yut_result.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../features/game/logic/board_graph.dart';
import '../features/game/logic/yut_engine.dart';
import '../features/game/logic/turn_timer.dart';
import '../core/constants.dart';

/// 게임 진행 상태: 턴, 윷 던지기, 말 이동, 타이머, 자동 플레이(탈주/타임아웃)
class GameProvider with ChangeNotifier {
  final GameRepository _repo = GameRepository();
  final AuthRepository _authRepo = AuthRepository();
  GameState? _state;
  StreamSubscription<GameState?>? _sub;
  TurnTimer _turnTimer = TurnTimer();
  int _turnRemainingSeconds = 0;
  String? _error;

  GameState? get state => _state;
  int get turnRemainingSeconds => _turnRemainingSeconds;
  String? get error => _error;

  void subscribeGame(String roomId) {
    _sub?.cancel();
    _sub = _repo.watchGame(roomId).listen((s) {
      _state = s;
      if (s?.currentTurn?.turnStartedAt != null && _isMyTurn(s!)) {
        _startTurnTimer();
      } else {
        _turnTimer.stop();
      }
      notifyListeners();
    });
  }

  bool _isMyTurn(GameState s) {
    final uid = _repo.currentUid;
    return uid != null && s.currentTurn?.currentUid == uid;
  }

  String? get currentUid => _authRepo.currentUid;

  void _startTurnTimer() {
    _turnTimer.start(
      onTick: (remaining) {
        _turnRemainingSeconds = remaining;
        notifyListeners();
      },
      onTimeout: () => _onTurnTimeout(),
    );
  }

  void disposeSubscription() {
    _turnTimer.stop();
    _sub?.cancel();
    _sub = null;
    _state = null;
  }

  /// 시간 초과 또는 탈주: AI가 윷 던지고 이동 가능한 말 중 랜덤 이동
  Future<void> _onTurnTimeout() async {
    final s = _state;
    final uid = currentUid;
    if (s == null || uid == null || s.currentTurn?.currentUid != uid) return;
    final result = YutEngine.throwYut();
    await _applyYutAndMove(s, result, autoMove: true);
  }

  /// 윷 던지기 (현재 턴 유저만)
  Future<void> throwYut(String roomId) async {
    final s = _state;
    final uid = currentUid;
    if (s == null || uid == null || s.currentTurn?.currentUid != uid) return;
    final result = YutEngine.throwYut();
    await _applyYutAndMove(s, result, autoMove: false);
  }

  int _teamIndexFromTurnIndex(GameState s, int turnIndex) {
    if (s.gameMode == 'team' && s.playerCount == 4) return turnIndex % 2;
    return turnIndex;
  }

  /// 말 이동 선택 (이동 가능한 말 중 하나 선택)
  Future<void> movePiece(String roomId, int turnIndex, int pieceIndex, int toNode) async {
    final s = _state;
    if (s == null || s.winnerUid != null) return;
    final uid = currentUid;
    if (s.currentTurn?.currentUid != uid) return;

    final teamIndex = _teamIndexFromTurnIndex(s, turnIndex);
    final team = s.allPieces[teamIndex];
    if (pieceIndex < 0 || pieceIndex >= team.pieces.length) return;
    final pos = team.pieces[pieceIndex];
    if (pos.isFinished) return;

    final steps = s.lastYutResult?.type.steps ?? 0;
    final expectedNode = YutEngine.movePiece(pos.nodeIndex, steps);
    if (toNode != expectedNode) return;

    final newPieces = s.allPieces.map((t) => TeamPieces(pieces: t.pieces.map((p) => p).toList())).toList();
    final newTeamPieces = newPieces[teamIndex].pieces.toList();
    final stacked = YutEngine.getStackedPieceIndices(team, pos.nodeIndex);
    final allToMove = [...stacked, pieceIndex].toSet().toList();

    for (final i in allToMove) {
      newTeamPieces[i] = PiecePosition(nodeIndex: toNode, isFinished: toNode == BoardGraph.goalNode);
    }
    newPieces[teamIndex] = TeamPieces(pieces: newTeamPieces);

    final captured = YutEngine.getCapturedPieces(newPieces, teamIndex, toNode);
    for (final c in captured) {
      final capturedTeam = newPieces[c.teamIndex].pieces.toList();
      capturedTeam[c.pieceIndex] = const PiecePosition(nodeIndex: 0, isFinished: false);
      newPieces[c.teamIndex] = TeamPieces(pieces: capturedTeam);
    }

    final hasExtra = s.lastYutResult?.type.canThrowAgain == true || captured.isNotEmpty;
    final nextTurnIndex = hasExtra ? s.currentTurn!.turnIndex : (s.currentTurn!.turnIndex + 1) % s.turnOrder.length;
    final nextUid = s.turnOrder[nextTurnIndex];

    String? winner;
    final finished = newPieces[teamIndex].pieces.where((p) => p.isFinished).length;
    if (finished >= AppConstants.piecesPerPlayer) winner = s.turnOrder[turnIndex];

    _turnTimer.stop();
    await _repo.updateState(
      roomId,
      allPieces: newPieces,
      currentTurn: TurnInfo(
        turnIndex: nextTurnIndex,
        currentUid: nextUid,
        hasExtraThrow: hasExtra,
        turnStartedAt: hasExtra ? DateTime.now() : null,
      ),
      lastYutResult: null,
      winnerUid: winner,
    );
  }

  Future<void> _applyYutAndMove(GameState s, YutResult result, {required bool autoMove}) async {
    _turnTimer.stop();
    final roomId = s.roomId;
    final turnIndex = s.currentTurn!.turnIndex;
    final teamIndex = _teamIndexFromTurnIndex(s, turnIndex);
    final team = s.allPieces[teamIndex];

    final steps = result.type.steps;
    final movable = <int>[];
    for (int i = 0; i < team.pieces.length; i++) {
      final p = team.pieces[i];
      if (p.isFinished) continue;
      final toNode = YutEngine.movePiece(p.nodeIndex, steps);
      if (toNode != p.nodeIndex || steps != 0) movable.add(i);
    }

    if (movable.isEmpty) {
      // 이동 가능한 말 없음 → 턴만 넘김
      final nextTurnIndex = (turnIndex + 1) % s.turnOrder.length;
      await _repo.updateState(
        roomId,
        currentTurn: TurnInfo(
          turnIndex: nextTurnIndex,
          currentUid: s.turnOrder[nextTurnIndex],
          hasExtraThrow: false,
          turnStartedAt: DateTime.now(),
        ),
        lastYutResult: null,
      );
      notifyListeners();
      return;
    }

    int chosenPiece;
    if (autoMove && movable.isNotEmpty) {
      chosenPiece = movable[movable.length > 1 ? DateTime.now().millisecondsSinceEpoch % movable.length : 0];
    } else {
      chosenPiece = movable.first;
      await _repo.updateState(
        roomId,
        lastYutResult: result,
      );
      notifyListeners();
      return;
    }

    final pos = team.pieces[chosenPiece];
    final toNode = YutEngine.movePiece(pos.nodeIndex, steps);
    final newPieces = s.allPieces.map((t) => TeamPieces(pieces: t.pieces.map((p) => p).toList())).toList();
    final newTeamPieces = newPieces[teamIndex].pieces.toList();
    final stacked = YutEngine.getStackedPieceIndices(team, pos.nodeIndex);
    final allToMove = [...stacked, chosenPiece].toSet().toList();
    for (final i in allToMove) {
      newTeamPieces[i] = PiecePosition(nodeIndex: toNode, isFinished: toNode == BoardGraph.goalNode);
    }
    newPieces[teamIndex] = TeamPieces(pieces: newTeamPieces);
    final captured = YutEngine.getCapturedPieces(newPieces, teamIndex, toNode);
    for (final c in captured) {
      final capturedTeam = newPieces[c.teamIndex].pieces.toList();
      capturedTeam[c.pieceIndex] = const PiecePosition(nodeIndex: 0, isFinished: false);
      newPieces[c.teamIndex] = TeamPieces(pieces: capturedTeam);
    }
    final hasExtra = result.type.canThrowAgain || captured.isNotEmpty;
    final nextTurnIndex = hasExtra ? turnIndex : (turnIndex + 1) % s.turnOrder.length;
    final nextUid = s.turnOrder[nextTurnIndex];
    String? winner;
    final finished = newPieces[teamIndex].pieces.where((p) => p.isFinished).length;
    if (finished >= AppConstants.piecesPerPlayer) winner = s.turnOrder[turnIndex];

    await _repo.updateState(
      roomId,
      allPieces: newPieces,
      currentTurn: TurnInfo(
        turnIndex: nextTurnIndex,
        currentUid: nextUid,
        hasExtraThrow: hasExtra,
        turnStartedAt: DateTime.now(),
      ),
      lastYutResult: null,
      winnerUid: winner,
    );
  }
}
