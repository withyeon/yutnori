/// 윷 던지기 결과
/// 도(1), 개(2), 걸(3), 윷(4), 모(5), 빽도(-1)

enum YutResultType {
  backDo,  // 빽도 -1
  do_,     // 도 1
  geol,    // 개 2
  gul,     // 걸 3
  yut,     // 윷 4
  mo,      // 모 5
}

extension YutResultTypeExt on YutResultType {
  /// 이동 칸 수 (빽도는 -1, 나머지는 1~5)
  int get steps {
    switch (this) {
      case YutResultType.backDo: return -1;
      case YutResultType.do_: return 1;
      case YutResultType.geol: return 2;
      case YutResultType.gul: return 3;
      case YutResultType.yut: return 4;
      case YutResultType.mo: return 5;
    }
  }

  /// 한 번 더 던지기 여부 (윷/모 또는 잡기 시)
  bool get canThrowAgain => this == YutResultType.yut || this == YutResultType.mo;

  String get displayName {
    switch (this) {
      case YutResultType.backDo: return '빽도';
      case YutResultType.do_: return '도';
      case YutResultType.geol: return '개';
      case YutResultType.gul: return '걸';
      case YutResultType.yut: return '윷';
      case YutResultType.mo: return '모';
    }
  }
}

class YutResult {
  final YutResultType type;
  /// 4개 윷가락 각각 평평(true)/둥근(false) 결과 (디버그/표시용)
  final List<bool> sticks;

  const YutResult({required this.type, required this.sticks});
}
