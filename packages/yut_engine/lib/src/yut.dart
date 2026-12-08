/// 윷을 던져 나온 결과.
enum Yut {
  backDo(-1, '빽도'),
  do_(1, '도'),
  gae(2, '개'),
  geol(3, '걸'),
  yut(4, '윷'),
  mo(5, '모');

  const Yut(this.steps, this.label);

  /// 이동 칸 수. 빽도는 -1.
  final int steps;

  /// 화면에 보여 줄 이름.
  final String label;

  /// 윷·모는 한 번 더 던진다.
  bool get grantsExtraThrow => this == Yut.yut || this == Yut.mo;

  bool get isBack => this == Yut.backDo;
}
