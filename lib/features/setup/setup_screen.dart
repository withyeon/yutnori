import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/rule_options.dart';
import '../game/game_screen.dart';

/// 팀 수와 규칙을 고르는 화면. [vsAi]면 상대는 AI다.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.vsAi = false});

  /// 청팀은 사람이 두고 나머지 팀은 AI가 둔다.
  final bool vsAi;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _teamCount = 2;
  RuleSet _rules = const RuleSet();
  AiLevel _level = AiLevel.normal;

  void _start() {
    final vsAi = widget.vsAi;
    final level = _level;
    final teams = [
      for (var i = 0; i < _teamCount; i++)
        TeamInfo(
          vsAi && i > 0 ? '${AppTheme.teamNames[i]} AI' : AppTheme.teamNames[i],
          AppTheme.teamColors[i],
        ),
    ];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          create: () => LocalGameController(
            rules: _rules,
            seatTeams: [for (var i = 0; i < _teamCount; i++) i],
            teams: teams,
            aiSeats: {
              if (vsAi)
                for (var i = 1; i < _teamCount; i++) i: level,
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.vsAi ? 'AI와 대전' : '한 기기에서 같이 하기')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.vsAi) ...[
                  const SectionHeading('난이도'),
                  SegmentedButton<AiLevel>(
                    segments: [
                      for (final level in AiLevel.values)
                        ButtonSegment(value: level, label: Text(level.label)),
                    ],
                    selected: {_level},
                    onSelectionChanged: (v) => setState(() => _level = v.first),
                  ),
                ],
                SectionHeading(widget.vsAi ? 'AI 상대 수' : '팀 수'),
                SegmentedButton<int>(
                  segments: [
                    for (var n = 2; n <= 4; n++)
                      ButtonSegment(
                        value: n,
                        label: Text(widget.vsAi ? '${n - 1}명' : '$n팀'),
                      ),
                  ],
                  selected: {_teamCount},
                  onSelectionChanged: (v) =>
                      setState(() => _teamCount = v.first),
                ),
                RuleOptions(
                  rules: _rules,
                  onChanged: (r) => setState(() => _rules = r),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _start,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text('시작', style: TextStyle(fontSize: 18)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
