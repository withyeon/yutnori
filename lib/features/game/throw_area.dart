import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';

/// 윷가락 네 개와 던지는 연출. 위로 쓸어 올리거나 누르면 던진다.
class ThrowArea extends StatefulWidget {
  const ThrowArea({super.key, required this.controller});
  final GameController controller;

  @override
  State<ThrowArea> createState() => _ThrowAreaState();
}

class _ThrowAreaState extends State<ThrowArea>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
    value: 1,
  );
  late int _seenSerial = widget.controller.throwSerial;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
  }

  @override
  void didUpdateWidget(ThrowArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
      _seenSerial = widget.controller.throwSerial;
      _anim.value = 1;
    }
  }

  void _onChange() {
    if (widget.controller.throwSerial != _seenSerial) {
      _seenSerial = widget.controller.throwSerial;
      _anim.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: c.canThrow ? c.throwYut : null,
      onVerticalDragEnd: (d) {
        if (c.canThrow && (d.primaryVelocity ?? 0) < -150) c.throwYut();
      },
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          final t = _anim.value;
          final outcome = c.lastThrow;
          final settled = t > 0.85;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 오른쪽 결과 글자와 폭을 맞춰 윷가락을 가운데에 둔다.
              const SizedBox(width: 96),
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Transform.translate(
                    offset: Offset(0, -46 * sin(pi * t)),
                    child: Transform.rotate(
                      angle: (1 - t) * (3 * pi + i * 0.9) * (i.isEven ? 1 : -1),
                      child: _Stick(
                        flat: outcome == null
                            ? false
                            : settled
                            ? outcome.flats[i]
                            : ((t * 16).floor() + i).isEven,
                        marked: i == 0,
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 96,
                child: Opacity(
                  opacity: settled && outcome != null ? 1 : 0,
                  child: Text(
                    outcome == null ? '' : (outcome.result?.label ?? '낙'),
                    textAlign: TextAlign.center,
                    semanticsLabel: outcome == null
                        ? null
                        : '결과 ${outcome.result?.label ?? '낙'}',
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.accentDeep,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 윷가락 하나. 배(평평한 면)는 밝고, 등(둥근 면)은 어둡고 무늬가 있다.
class _Stick extends StatelessWidget {
  const _Stick({required this.flat, required this.marked});
  final bool flat;

  /// 빽도 표시가 있는 윷가락. 배 쪽에 점이 찍혀 있다.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 84,
      decoration: BoxDecoration(
        color: flat ? const Color(0xFFF6EBD4) : AppTheme.woodDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.accentDeep, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: flat
          ? (marked
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppTheme.accentDeep,
                      shape: BoxShape.circle,
                    ),
                  )
                : null)
          : const Text(
              '✕\n✕\n✕',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.woodPale,
                fontSize: 13,
                height: 1.5,
              ),
            ),
    );
  }
}
