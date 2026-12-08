import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';

/// 윷판과 그 위의 말.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.controller,
    required this.sources,
    required this.selectedNode,
    required this.destinations,
    required this.onStackTap,
    required this.onDestinationTap,
  });

  final GameController controller;

  /// 지금 차례인 팀의 묶음 가운데 움직일 수 있는 칸.
  final Set<int> sources;
  final int? selectedNode;

  /// 고른 말이 갈 수 있는 곳.
  final List<MoveOption> destinations;
  final ValueChanged<int> onStackTap;
  final ValueChanged<MoveOption> onDestinationTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final inset = side * 0.09;
        final span = side - inset * 2;
        Offset at(int node) {
          final (x, y) = Board.position(node);
          return Offset(inset + x * span, inset + y * span);
        }

        final pieceSize = side * 0.1;
        final state = controller.state;
        final token = controller.movingToken;

        Widget placed(Offset center, double size, Widget child, {Key? key}) {
          return Positioned(
            key: key,
            left: center.dx - size / 2,
            top: center.dy - size / 2,
            width: size,
            height: size,
            child: child,
          );
        }

        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _BoardPainter(inset: inset)),
                ),
                for (var t = 0; t < state.teamCount; t++)
                  for (final stack in state.teams[t].stacks)
                    if (!(token != null &&
                        token.team == t &&
                        token.hiddenNode == stack.node))
                      placed(
                        at(stack.node),
                        pieceSize,
                        _Piece(
                          color: controller.teams[t].color,
                          count: stack.count,
                          highlighted:
                              t == state.team && sources.contains(stack.node),
                          selected:
                              t == state.team && selectedNode == stack.node,
                          onTap: t == state.team && sources.contains(stack.node)
                              ? () => onStackTap(stack.node)
                              : null,
                        ),
                      ),
                for (final option in destinations)
                  placed(
                    at(option.toNode),
                    pieceSize * 1.25,
                    _Destination(
                      option: option,
                      onTap: () => onDestinationTap(option),
                    ),
                  ),
                if (token != null)
                  AnimatedPositioned(
                    key: const ValueKey('moving-token'),
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    left: at(token.node).dx - pieceSize / 2,
                    top: at(token.node).dy - pieceSize / 2,
                    width: pieceSize,
                    height: pieceSize,
                    child: _Piece(
                      color: controller.teams[token.team].color,
                      count: token.count,
                      highlighted: false,
                      selected: true,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({
    required this.color,
    required this.count,
    required this.highlighted,
    required this.selected,
    this.onTap,
  });

  final Color color;
  final int count;
  final bool highlighted;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, c) => Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? AppTheme.accentDeep : Colors.white,
              width: c.maxWidth * (selected ? 0.12 : 0.08),
            ),
            boxShadow: [
              if (highlighted)
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.9),
                  blurRadius: c.maxWidth * 0.3,
                  spreadRadius: c.maxWidth * 0.08,
                ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 3,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: count > 1
              ? Text(
                  '$count',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: c.maxWidth * 0.5,
                    height: 1,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({required this.option, required this.onTap});
  final MoveOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, c) => Container(
          decoration: BoxDecoration(
            color: AppTheme.accentDeep.withValues(alpha: 0.82),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          alignment: Alignment.center,
          child: Text(
            option.captures
                ? '${option.result.label}\n잡기'
                : option.result.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: c.maxWidth * (option.captures ? 0.27 : 0.36),
              height: 1.05,
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({required this.inset});
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final span = side - inset * 2;
    Offset at(int node) {
      final (x, y) = Board.position(node);
      return Offset(inset + x * span, inset + y * span);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(side * 0.04)),
      Paint()..color = AppTheme.woodLight,
    );

    final line = Paint()
      ..color = AppTheme.woodDark
      ..strokeWidth = side * 0.008
      ..style = PaintingStyle.stroke;
    for (final (a, b) in Board.edges) {
      canvas.drawLine(at(a), at(b), line);
    }

    final fill = Paint()..color = AppTheme.woodPale;
    final ring = Paint()
      ..color = AppTheme.woodDark
      ..strokeWidth = side * 0.006
      ..style = PaintingStyle.stroke;
    for (var n = 0; n < Board.nodeCount; n++) {
      final corner = Board.isCorner(n);
      final r = side * (corner ? 0.043 : 0.027);
      canvas.drawCircle(at(n), r, fill);
      canvas.drawCircle(at(n), r, ring);
      if (corner) canvas.drawCircle(at(n), r * 0.72, ring);
    }

    final label = TextPainter(
      text: TextSpan(
        text: '출발',
        style: TextStyle(
          color: AppTheme.accentDeep,
          fontSize: side * 0.03,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final start = at(Board.start);
    label.paint(
      canvas,
      Offset(start.dx - label.width / 2, start.dy + side * 0.046),
    );
  }

  @override
  bool shouldRepaint(_BoardPainter oldDelegate) => oldDelegate.inset != inset;
}
