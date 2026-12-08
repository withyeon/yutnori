import 'rules.dart';
import 'yut.dart';

/// 판 위 한 칸에 함께 있는 같은 팀 말 묶음. 업은 말은 한 묶음으로 움직인다.
class PieceStack {
  PieceStack({required List<int> trail, required this.count})
      : assert(trail.isNotEmpty),
        assert(count >= 1),
        trail = List.unmodifiable(trail);

  /// 지나온 칸. 마지막이 지금 있는 칸이다. 빽도로 되돌아갈 때 쓴다.
  final List<int> trail;

  /// 묶음에 든 말 개수.
  final int count;

  int get node => trail.last;
}

/// 한 팀의 말 현황.
class TeamState {
  TeamState(
      {required this.home,
      required this.finished,
      List<PieceStack> stacks = const []})
      : stacks = List.unmodifiable(stacks);

  /// 아직 판에 오르지 않은 말 개수.
  final int home;

  /// 난 말 개수.
  final int finished;

  /// 판 위 묶음들. 한 칸에 같은 팀 묶음은 하나뿐이다.
  final List<PieceStack> stacks;

  PieceStack? stackAt(int node) {
    for (final s in stacks) {
      if (s.node == node) return s;
    }
    return null;
  }

  int get onBoard => stacks.fold(0, (sum, s) => sum + s.count);
}

enum Phase { throwing, moving, finished }

/// 게임 한 판의 전체 상태. 바꾸지 않고 새로 만든다.
class GameState {
  GameState({
    required this.rules,
    required List<int> seatTeams,
    required List<TeamState> teams,
    required this.seat,
    required this.phase,
    required this.throwsLeft,
    required List<Yut> pending,
    this.winner,
  })  : seatTeams = List.unmodifiable(seatTeams),
        teams = List.unmodifiable(teams),
        pending = List.unmodifiable(pending);

  /// 새 판. [seatTeams]는 차례 순서대로 각 자리가 속한 팀 번호다.
  /// 개인전 3명은 `[0, 1, 2]`, 2대2 팀전은 `[0, 1, 0, 1]`.
  factory GameState.initial(
      {RuleSet rules = const RuleSet(), required List<int> seatTeams}) {
    assert(seatTeams.isNotEmpty);
    final teamCount = seatTeams.reduce((a, b) => a > b ? a : b) + 1;
    assert(teamCount >= 2, '팀은 둘 이상이어야 한다');
    return GameState(
      rules: rules,
      seatTeams: seatTeams,
      teams: List.generate(
          teamCount, (_) => TeamState(home: rules.pieceCount, finished: 0)),
      seat: 0,
      phase: Phase.throwing,
      throwsLeft: 1,
      pending: const [],
    );
  }

  final RuleSet rules;
  final List<int> seatTeams;
  final List<TeamState> teams;

  /// 지금 차례인 자리.
  final int seat;
  final Phase phase;

  /// 이번 턴에 더 던질 수 있는 횟수.
  final int throwsLeft;

  /// 던져 놓고 아직 말에 쓰지 않은 결과.
  final List<Yut> pending;

  /// 이긴 팀. 게임이 끝나기 전에는 null.
  final int? winner;

  /// 지금 차례인 팀.
  int get team => seatTeams[seat];
  int get teamCount => teams.length;
  TeamState get current => teams[team];

  GameState copyWith({
    List<TeamState>? teams,
    int? seat,
    Phase? phase,
    int? throwsLeft,
    List<Yut>? pending,
    int? winner,
  }) {
    return GameState(
      rules: rules,
      seatTeams: seatTeams,
      teams: teams ?? this.teams,
      seat: seat ?? this.seat,
      phase: phase ?? this.phase,
      throwsLeft: throwsLeft ?? this.throwsLeft,
      pending: pending ?? this.pending,
      winner: winner ?? this.winner,
    );
  }
}
