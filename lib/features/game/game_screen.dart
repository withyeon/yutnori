import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/constants.dart';
import '../../data/models/game_state.dart';
import '../../data/models/yut_result.dart';
import '../../providers/auth_provider.dart';
import '../../providers/game_provider.dart';
import '../../widgets/wood_card.dart';
import '../../widgets/yut_stick_widget.dart';
import 'logic/board_graph.dart';
import 'logic/yut_engine.dart';
import 'board/yut_board.dart';

/// 윷놀이 게임 화면: 윷판, 턴 표시, 윷 던지기, 말 이동 선택, 15초 타이머
class GameScreen extends StatefulWidget {
  final String roomId;

  const GameScreen({super.key, required this.roomId});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  int? _selectedTeamIndex;
  int? _selectedPieceIndex;

  @override
  void initState() {
    super.initState();
    context.read<GameProvider>().subscribeGame(widget.roomId);
  }

  @override
  void dispose() {
    context.read<GameProvider>().disposeSubscription();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final game = context.watch<GameProvider>();
    final state = game.state;
    final uid = auth.uid;

    if (state == null) {
      return Scaffold(
        backgroundColor: AppTheme.woodPale,
        appBar: AppBar(title: const Text('윷놀이')),
        body: const Center(child: CircularProgressIndicator(color: AppTheme.woodDark)),
      );
    }

    final isMyTurn = state.currentTurn?.currentUid == uid;
    final lastResult = state.lastYutResult;
    final steps = lastResult?.type.steps ?? 0;
    final turnIndex = state.currentTurn?.turnIndex ?? 0;
    final team = state.allPieces[turnIndex];
    final movablePieces = <int>[];
    if (lastResult != null && isMyTurn) {
      for (int i = 0; i < team.pieces.length; i++) {
        final p = team.pieces[i];
        if (p.isFinished) continue;
        final toNode = YutEngine.movePiece(p.nodeIndex, steps);
        if (toNode != p.nodeIndex || steps != 0) movablePieces.add(i);
      }
    }

    return Scaffold(
      backgroundColor: AppTheme.woodPale,
      appBar: AppBar(
        title: const Text('윷놀이'),
        actions: [
          if (game.turnRemainingSeconds > 0 && isMyTurn)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${game.turnRemainingSeconds}초',
                  style: const TextStyle(color: AppTheme.textOnDark, fontSize: 18),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (state.winnerUid != null)
            WoodCard(
              padding: const EdgeInsets.all(12),
              child: Text(
                state.winnerUid == uid ? '승리!' : '패배',
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          if (state.winnerUid == null && lastResult != null)
            WoodCard(
              padding: const EdgeInsets.all(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${lastResult.type.displayName} ', style: const TextStyle(color: AppTheme.textPrimary, fontSize: 18)),
                  ...lastResult.sticks.asMap().entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: YutStickWidget(
                      isFlat: e.value,
                      isBackDo: e.key == AppConstants.backDoStickIndex,
                    ),
                  )),
                ],
              ),
            ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: YutBoard(
                  state: state,
                  currentUid: uid,
                  selectedTeamIndex: _selectedTeamIndex,
                  selectedPieceIndex: _selectedPieceIndex,
                ),
              ),
            ),
          ),
          if (state.winnerUid == null) ...[
            if (isMyTurn && lastResult == null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => game.throwYut(widget.roomId),
                    child: const Text('윷 던지기'),
                  ),
                ),
              )
            else if (isMyTurn && lastResult != null && movablePieces.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: movablePieces.map((pieceIndex) {
                    final pos = team.pieces[pieceIndex];
                    final toNode = YutEngine.movePiece(pos.nodeIndex, steps);
                    return ActionChip(
                      label: Text('말 ${pieceIndex + 1} → ${toNode}번'),
                      onPressed: () {
                        game.movePiece(widget.roomId, turnIndex, pieceIndex, toNode);
                        setState(() {
                          _selectedTeamIndex = null;
                          _selectedPieceIndex = null;
                        });
                      },
                    );
                  }).toList(),
                ),
              )
            else if (isMyTurn && lastResult != null && movablePieces.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('이동 가능한 말이 없습니다. 턴이 넘어갑니다.', style: TextStyle(color: AppTheme.textSecondary)),
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${state.currentTurn?.currentUid == uid ? "내" : "상대"} 턴',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
