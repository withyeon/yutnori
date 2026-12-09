import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import 'board_view.dart';
import 'throw_area.dart';

/// 게임 한 판의 화면. 어떤 모드든 [GameController]만 본다.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.create, this.canRestart = true});

  /// 새 판을 만든다. 다시 하기에서도 부른다.
  final GameController Function() create;

  /// 끝난 뒤 같은 설정으로 다시 할 수 있는지. 온라인 방은 다시 만들어야 한다.
  final bool canRestart;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameController _c;
  bool _homeSelected = false;
  int? _selectedNode;
  bool _resultShown = false;

  @override
  void initState() {
    super.initState();
    _c = widget.create()..addListener(_onChange);
  }

  @override
  void dispose() {
    _c
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {
      if (_c.moves.isEmpty) _clearSelection();
    });
    if (_c.state.phase == Phase.finished && !_resultShown) {
      _resultShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }
  }

  void _clearSelection() {
    _homeSelected = false;
    _selectedNode = null;
  }

  List<MoveOption> _optionsFor({required bool home, int? node}) {
    return [
      for (final m in _c.moves)
        if (home ? m.fromHome : m.fromNode == node) m,
    ];
  }

  void _pick({required bool home, int? node}) {
    final options = _optionsFor(home: home, node: node);
    if (options.isEmpty) return;
    if (options.length == 1) {
      _move(options.single);
      return;
    }
    setState(() {
      _homeSelected = home;
      _selectedNode = node;
    });
  }

  void _move(MoveOption option) {
    setState(_clearSelection);
    _c.move(option);
  }

  void _restart() {
    setState(() {
      _c
        ..removeListener(_onChange)
        ..dispose();
      _c = widget.create()..addListener(_onChange);
      _clearSelection();
      _resultShown = false;
    });
  }

  Future<void> _showResult() async {
    final winner = _c.teams[_c.state.winner!];
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('${winner.name} 승리!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('처음으로'),
          ),
          if (widget.canRestart)
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('다시 하기'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (again == true) {
      _restart();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('게임을 그만둘까요?'),
        content: const Text('지금 판은 저장되지 않습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속하기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('그만두기'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moves = _c.moves;
    final selected = (_homeSelected || _selectedNode != null)
        ? _optionsFor(home: _homeSelected, node: _selectedNode)
        : const <MoveOption>[];

    final board = Padding(
      padding: const EdgeInsets.all(8),
      child: BoardView(
        controller: _c,
        sources: {
          for (final m in moves)
            if (!m.fromHome) m.fromNode!,
        },
        selectedNode: _selectedNode,
        destinations: [
          for (final o in selected)
            if (!o.finishes) o,
        ],
        onStackTap: (node) => _pick(home: false, node: node),
        onDestinationTap: _move,
      ),
    );
    Widget teamBar(Axis axis) => _TeamBar(
      controller: _c,
      axis: axis,
      homeMovable: moves.any((m) => m.fromHome),
      homeSelected: _homeSelected,
      onHomeTap: () => _pick(home: true),
    );
    final panel = _Panel(
      controller: _c,
      finishing: [
        for (final o in selected)
          if (o.finishes) o,
      ],
      choosing: selected.isNotEmpty,
      onFinish: _move,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('윷놀이'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: '그만두기',
            onPressed: _confirmExit,
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > constraints.maxHeight) {
                return Row(
                  children: [
                    Expanded(child: board),
                    SizedBox(
                      width: 360,
                      child: Column(
                        children: [
                          teamBar(Axis.vertical),
                          Expanded(child: Center(child: panel)),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  teamBar(Axis.horizontal),
                  Expanded(child: board),
                  panel,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 팀별 대기 말과 난 말. 차례인 팀을 굵게 표시한다.
class _TeamBar extends StatelessWidget {
  const _TeamBar({
    required this.controller,
    required this.axis,
    required this.homeMovable,
    required this.homeSelected,
    required this.onHomeTap,
  });

  final GameController controller;
  final Axis axis;
  final bool homeMovable;
  final bool homeSelected;
  final VoidCallback onHomeTap;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final tiles = [
      for (var t = 0; t < state.teamCount; t++)
        _TeamTile(
          info: controller.teams[t],
          team: state.teams[t],
          total: state.rules.pieceCount,
          current: state.phase != Phase.finished && t == state.team,
          homeMovable: t == state.team && homeMovable,
          homeSelected: t == state.team && homeSelected,
          onHomeTap: onHomeTap,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: axis == Axis.horizontal
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final tile in tiles) Expanded(child: tile)],
              ),
            )
          : Column(children: tiles),
    );
  }
}

class _TeamTile extends StatelessWidget {
  const _TeamTile({
    required this.info,
    required this.team,
    required this.total,
    required this.current,
    required this.homeMovable,
    required this.homeSelected,
    required this.onHomeTap,
  });

  final TeamInfo info;
  final TeamState team;
  final int total;
  final bool current;
  final bool homeMovable;
  final bool homeSelected;
  final VoidCallback onHomeTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: homeMovable ? onHomeTap : null,
      child: Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: current ? Colors.white : AppTheme.woodPale,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: current
                ? info.color
                : AppTheme.woodMedium.withValues(alpha: 0.5),
            width: current ? 3 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              current ? '${info.name} 차례' : info.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: info.color,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var i = 0; i < total; i++)
                  Container(
                    width: 13,
                    height: 13,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      // 채운 점은 대기 중, 빈 점은 판 위, 체크는 난 말.
                      color: i < team.home ? info.color : Colors.transparent,
                      border: Border.all(color: info.color, width: 1.5),
                    ),
                    child: i >= total - team.finished
                        ? Icon(Icons.check, size: 9, color: info.color)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '대기 ${team.home} · 났음 ${team.finished}',
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
            // 버튼이 나타날 때 윷판 크기가 바뀌지 않도록 자리를 늘 잡아 둔다.
            Visibility(
              visible: homeMovable,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: homeSelected ? AppTheme.accentDeep : info.color,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  '새 말 올리기',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 윷가락, 던진 결과, 안내 문구.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.controller,
    required this.finishing,
    required this.choosing,
    required this.onFinish,
  });

  final GameController controller;

  /// 고른 말을 내보낼 수 있는 수.
  final List<MoveOption> finishing;

  /// 말을 골라 놓고 갈 곳을 정하는 중.
  final bool choosing;
  final ValueChanged<MoveOption> onFinish;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final state = c.state;
    final String hint;
    if (state.phase == Phase.finished) {
      hint = '게임이 끝났습니다';
    } else if (!c.localTurn) {
      hint = '${c.teams[state.team].name} 차례입니다. 잠시 기다려 주세요';
    } else if (c.busy) {
      hint = ' ';
    } else if (state.phase == Phase.throwing) {
      hint = '위로 쓸어 올리거나 눌러서 윷을 던지세요';
    } else if (choosing) {
      hint = '갈 곳을 누르세요';
    } else {
      hint = '움직일 말을 누르세요';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 22,
            child: Text(
              c.message ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.accentDeep,
                fontSize: 15,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final result in state.pending)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.woodDark,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      result.label,
                      style: const TextStyle(
                        color: AppTheme.textOnDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 150, child: ThrowArea(controller: c)),
          SizedBox(
            height: 44,
            child: finishing.isNotEmpty
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final o in finishing)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ElevatedButton(
                            onPressed: () => onFinish(o),
                            child: Text(
                              '${o.result.label}${o.result == Yut.yut ? '으로' : '로'} 나기',
                            ),
                          ),
                        ),
                    ],
                  )
                : c.canThrow
                ? ElevatedButton(
                    onPressed: c.throwYut,
                    child: const Text('윷 던지기'),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
