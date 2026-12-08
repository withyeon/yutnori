import 'dart:math';

import 'rules.dart';
import 'yut.dart';

/// 윷가락 하나가 배(평평한 면)를 보일 확률.
const double flatChance = 0.6;

/// 한 번 던진 결과.
class ThrowOutcome {
  ThrowOutcome({required this.result, required List<bool> flats})
      : assert(flats.length == 4),
        flats = List.unmodifiable(flats);

  /// 낙이면 null.
  final Yut? result;

  /// 윷가락 네 개가 배를 보이는지. 0번이 빽도 표시가 있는 윷가락이다.
  final List<bool> flats;

  bool get isNak => result == null;
}

/// 윷가락 네 개의 모양으로 결과를 정한다. 배가 하나면 도, 둘이면 개,
/// 셋이면 걸, 넷이면 윷, 없으면 모. 배가 0번 윷가락 하나뿐이면 빽도.
Yut resultOfFlats(List<bool> flats, {bool backDo = true}) {
  final count = flats.where((f) => f).length;
  return switch (count) {
    0 => Yut.mo,
    1 => (backDo && flats[0]) ? Yut.backDo : Yut.do_,
    2 => Yut.gae,
    3 => Yut.geol,
    _ => Yut.yut,
  };
}

/// 윷을 던진다. 같은 [Random] 시드면 같은 결과가 나온다.
class YutThrower {
  YutThrower(this.rules, [Random? random])
      : _random = random ?? Random.secure();

  final RuleSet rules;
  final Random _random;

  ThrowOutcome throwSticks() {
    final flats = List.generate(4, (_) => _random.nextDouble() < flatChance);
    if (rules.nak && _random.nextDouble() < rules.nakChance) {
      return ThrowOutcome(result: null, flats: flats);
    }
    return ThrowOutcome(
        result: resultOfFlats(flats, backDo: rules.backDo), flats: flats);
  }
}

/// 설정 화면에 공개할 확률표. 낙이 켜져 있으면 null 키에 낙 확률이 든다.
Map<Yut?, double> throwProbabilities(RuleSet rules) {
  const p = flatChance;
  const q = 1 - flatChance;
  final oneFlat = 4 * p * q * q * q;
  final live = rules.nak ? 1 - rules.nakChance : 1.0;
  return {
    if (rules.backDo) Yut.backDo: oneFlat / 4 * live,
    Yut.do_: (rules.backDo ? oneFlat * 3 / 4 : oneFlat) * live,
    Yut.gae: 6 * p * p * q * q * live,
    Yut.geol: 4 * p * p * p * q * live,
    Yut.yut: p * p * p * p * live,
    Yut.mo: q * q * q * q * live,
    if (rules.nak) null: rules.nakChance,
  };
}
