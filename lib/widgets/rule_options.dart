import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../core/theme.dart';

/// 설정 화면의 작은 제목.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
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

/// 말 개수와 규칙 옵션, 그 규칙에서의 확률표. 모든 모드의 설정 화면이 같이 쓴다.
class RuleOptions extends StatelessWidget {
  const RuleOptions({super.key, required this.rules, required this.onChanged});

  final RuleSet rules;
  final ValueChanged<RuleSet> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading('말 개수'),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 2, label: Text('2개')),
            ButtonSegment(value: 3, label: Text('3개')),
            ButtonSegment(value: 4, label: Text('4개')),
          ],
          selected: {rules.pieceCount},
          onSelectionChanged: (v) =>
              onChanged(rules.copyWith(pieceCount: v.first)),
        ),
        const SectionHeading('규칙'),
        SwitchListTile(
          title: const Text('빽도'),
          subtitle: const Text('표시된 윷가락 하나만 배가 나오면 한 칸 뒤로'),
          value: rules.backDo,
          onChanged: (v) => onChanged(rules.copyWith(backDo: v)),
        ),
        if (rules.backDo)
          SwitchListTile(
            title: const Text('판에 말이 없을 때 빽도는 도로 치기'),
            subtitle: const Text('끄면 그 결과는 버립니다'),
            value: rules.backDoWithoutPiece == BackDoWithoutPiece.asDo,
            onChanged: (v) => onChanged(
              rules.copyWith(
                backDoWithoutPiece: v
                    ? BackDoWithoutPiece.asDo
                    : BackDoWithoutPiece.discard,
              ),
            ),
          ),
        SwitchListTile(
          title: const Text('낙'),
          subtitle: Text('${(rules.nakChance * 100).round()}% 확률로 던지기가 무효'),
          value: rules.nak,
          onChanged: (v) => onChanged(rules.copyWith(nak: v)),
        ),
        SwitchListTile(
          title: const Text('윷·모로 잡으면 한 번 더 얹기'),
          subtitle: const Text('끄면 윷·모로 얻은 한 번만 더 던집니다'),
          value: rules.stackCaptureBonus,
          onChanged: (v) => onChanged(rules.copyWith(stackCaptureBonus: v)),
        ),
        const SectionHeading('확률'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in throwProbabilities(rules).entries)
              Chip(
                label: Text(
                  '${entry.key?.label ?? '낙'} ${(entry.value * 100).toStringAsFixed(1)}%',
                ),
              ),
          ],
        ),
      ],
    );
  }
}
