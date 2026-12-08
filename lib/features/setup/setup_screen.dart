import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../game/game_screen.dart';

/// 팀 수와 규칙을 고르는 화면.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _teamCount = 2;
  RuleSet _rules = const RuleSet();

  void _start() {
    final teams = [
      for (var i = 0; i < _teamCount; i++)
        TeamInfo(AppTheme.teamNames[i], AppTheme.teamColors[i]),
    ];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          create: () => LocalGameController(
            rules: _rules,
            seatTeams: [for (var i = 0; i < _teamCount; i++) i],
            teams: teams,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('한 기기에서 같이 하기')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const _Heading('팀 수'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2팀')),
                    ButtonSegment(value: 3, label: Text('3팀')),
                    ButtonSegment(value: 4, label: Text('4팀')),
                  ],
                  selected: {_teamCount},
                  onSelectionChanged: (v) =>
                      setState(() => _teamCount = v.first),
                ),
                const _Heading('말 개수'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2개')),
                    ButtonSegment(value: 3, label: Text('3개')),
                    ButtonSegment(value: 4, label: Text('4개')),
                  ],
                  selected: {_rules.pieceCount},
                  onSelectionChanged: (v) => setState(
                    () => _rules = _rules.copyWith(pieceCount: v.first),
                  ),
                ),
                const _Heading('규칙'),
                SwitchListTile(
                  title: const Text('빽도'),
                  subtitle: const Text('표시된 윷가락 하나만 배가 나오면 한 칸 뒤로'),
                  value: _rules.backDo,
                  onChanged: (v) =>
                      setState(() => _rules = _rules.copyWith(backDo: v)),
                ),
                if (_rules.backDo)
                  SwitchListTile(
                    title: const Text('판에 말이 없을 때 빽도는 도로 치기'),
                    subtitle: const Text('끄면 그 결과는 버립니다'),
                    value: _rules.backDoWithoutPiece == BackDoWithoutPiece.asDo,
                    onChanged: (v) => setState(
                      () => _rules = _rules.copyWith(
                        backDoWithoutPiece: v
                            ? BackDoWithoutPiece.asDo
                            : BackDoWithoutPiece.discard,
                      ),
                    ),
                  ),
                SwitchListTile(
                  title: const Text('낙'),
                  subtitle: Text(
                    '${(_rules.nakChance * 100).round()}% 확률로 던지기가 무효',
                  ),
                  value: _rules.nak,
                  onChanged: (v) =>
                      setState(() => _rules = _rules.copyWith(nak: v)),
                ),
                SwitchListTile(
                  title: const Text('윷·모로 잡으면 한 번 더 얹기'),
                  subtitle: const Text('끄면 윷·모로 얻은 한 번만 더 던집니다'),
                  value: _rules.stackCaptureBonus,
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(stackCaptureBonus: v),
                  ),
                ),
                const _Heading('확률'),
                _ProbabilityTable(rules: _rules),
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

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }
}

/// 지금 규칙에서 각 결과가 나올 확률.
class _ProbabilityTable extends StatelessWidget {
  const _ProbabilityTable({required this.rules});
  final RuleSet rules;

  @override
  Widget build(BuildContext context) {
    final table = throwProbabilities(rules);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in table.entries)
          Chip(
            label: Text(
              '${entry.key?.label ?? '낙'} ${(entry.value * 100).toStringAsFixed(1)}%',
            ),
          ),
      ],
    );
  }
}
