/// 판에 내 말이 하나도 없을 때 빽도가 나오면 어떻게 할지.
enum BackDoWithoutPiece {
  /// 그 결과는 버린다.
  discard,

  /// 도로 친다.
  asDo,
}

/// 집안·지역마다 다른 규칙을 켜고 끄는 옵션.
class RuleSet {
  const RuleSet({
    this.pieceCount = 4,
    this.backDo = true,
    this.backDoWithoutPiece = BackDoWithoutPiece.discard,
    this.nak = false,
    this.nakChance = 0.05,
    this.stackCaptureBonus = false,
    this.turnSeconds = 30,
  })  : assert(pieceCount >= 1 && pieceCount <= 4),
        assert(nakChance >= 0 && nakChance < 1);

  /// 팀마다 말 개수 (1~4).
  final int pieceCount;

  /// 빽도 사용 여부. 끄면 빽도 윷가락도 그냥 도로 친다.
  final bool backDo;

  final BackDoWithoutPiece backDoWithoutPiece;

  /// 낙 사용 여부. 낙이면 그 던지기는 무효다.
  final bool nak;

  /// 낙이 나올 확률 (0 이상 1 미만).
  final double nakChance;

  /// 윷·모로 상대 말을 잡았을 때 던질 기회를 하나 더 얹어 줄지.
  /// false면 윷·모로 얻은 한 번만 더 던진다.
  final bool stackCaptureBonus;

  /// 한 턴 제한 시간(초). 0이면 제한 없음. 엔진은 쓰지 않고 화면·서버가 쓴다.
  final int turnSeconds;

  RuleSet copyWith({
    int? pieceCount,
    bool? backDo,
    BackDoWithoutPiece? backDoWithoutPiece,
    bool? nak,
    double? nakChance,
    bool? stackCaptureBonus,
    int? turnSeconds,
  }) {
    return RuleSet(
      pieceCount: pieceCount ?? this.pieceCount,
      backDo: backDo ?? this.backDo,
      backDoWithoutPiece: backDoWithoutPiece ?? this.backDoWithoutPiece,
      nak: nak ?? this.nak,
      nakChance: nakChance ?? this.nakChance,
      stackCaptureBonus: stackCaptureBonus ?? this.stackCaptureBonus,
      turnSeconds: turnSeconds ?? this.turnSeconds,
    );
  }
}
