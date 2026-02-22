import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../../../data/models/game_state.dart';
import '../logic/board_graph.dart';
import 'board_path.dart';

/// 윷판 그리기: 경로선 + 29개 노드 + 말
class YutBoard extends StatelessWidget {
  final GameState state;
  final String? currentUid;
  final int? selectedTeamIndex;
  final int? selectedPieceIndex;
  final void Function(int teamIndex, int pieceIndex, int toNode)? onPieceTap;

  const YutBoard({
    super.key,
    required this.state,
    this.currentUid,
    this.selectedTeamIndex,
    this.selectedPieceIndex,
    this.onPieceTap,
  });

  static const List<Color> teamColors = [
    AppTheme.pieceBlue,
    AppTheme.pieceGreen,
    AppTheme.pieceAmber,
    AppTheme.pieceBrown,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final path = BoardPath(constraints.biggest);
        return CustomPaint(
          size: constraints.biggest,
          painter: _BoardPainter(
            path: path,
            state: state,
            currentUid: currentUid,
            selectedTeamIndex: selectedTeamIndex,
            selectedPieceIndex: selectedPieceIndex,
            onPieceTap: onPieceTap,
          ),
        );
      },
    );
  }
}

class _BoardPainter extends CustomPainter {
  final BoardPath path;
  final GameState state;
  final String? currentUid;
  final int? selectedTeamIndex;
  final int? selectedPieceIndex;
  final void Function(int teamIndex, int pieceIndex, int toNode)? onPieceTap;

  _BoardPainter({
    required this.path,
    required this.state,
    this.currentUid,
    this.selectedTeamIndex,
    this.selectedPieceIndex,
    this.onPieceTap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final nodeRadius = path.nodeRadius;

    for (int i = 0; i < BoardGraph.nodeCount; i++) {
      final o = path.getOffset(i);
      final paint = Paint()
        ..color = AppTheme.woodDark.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(o, nodeRadius, paint);
      canvas.drawCircle(o, nodeRadius - 2, Paint()..color = AppTheme.woodPale);
    }

    for (int t = 0; t < state.allPieces.length; t++) {
      final team = state.allPieces[t];
      final color = YutBoard.teamColors[t % YutBoard.teamColors.length];
      for (int p = 0; p < team.pieces.length; p++) {
        final pos = team.pieces[p];
        if (pos.isFinished) continue;
        final o = path.getOffset(pos.nodeIndex);
        final isSelected = selectedTeamIndex == t && selectedPieceIndex == p;
        canvas.drawCircle(o, nodeRadius - 4, Paint()..color = color);
        if (isSelected) {
          canvas.drawCircle(o, nodeRadius - 2, Paint()..color = AppTheme.accentDeep..style = PaintingStyle.stroke..strokeWidth = 3);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
