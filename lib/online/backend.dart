import 'package:yut_engine/yut_engine.dart';

/// 방에 들어온 사람.
class RoomPlayer {
  const RoomPlayer({required this.uid, required this.name});
  final String uid;
  final String name;
}

/// 친구끼리 코드로 들어오는 방. 공개 목록은 없다.
class Room {
  Room({
    required this.code,
    required this.hostUid,
    required this.rules,
    required this.maxPlayers,
    required this.teamMode,
    required List<RoomPlayer> players,
    required this.started,
  }) : players = List.unmodifiable(players);

  /// 초대할 때 알려 주는 여섯 자리 코드.
  final String code;
  final String hostUid;
  final RuleSet rules;

  /// 정원 (2~4).
  final int maxPlayers;

  /// 2대2 팀전. 들어온 순서대로 청·홍·청·홍 팀이 된다.
  final bool teamMode;

  /// 들어온 순서가 곧 차례 순서다.
  final List<RoomPlayer> players;
  final bool started;

  /// 차례 순서대로 각 자리의 팀 번호.
  List<int> get seatTeams => [
    for (var i = 0; i < players.length; i++) teamMode ? i % 2 : i,
  ];

  /// 시작할 수 있는 인원인지.
  bool get canStart => teamMode ? players.length == 4 : players.length >= 2;

  int seatOf(String uid) => players.indexWhere((p) => p.uid == uid);

  Room copyWith({List<RoomPlayer>? players, bool? started, String? hostUid}) {
    return Room(
      code: code,
      hostUid: hostUid ?? this.hostUid,
      rules: rules,
      maxPlayers: maxPlayers,
      teamMode: teamMode,
      players: players ?? this.players,
      started: started ?? this.started,
    );
  }
}

/// 서버에 저장된 한 판. 행동 하나마다 [version]이 하나씩 오른다.
class OnlineGame {
  const OnlineGame({
    required this.version,
    required this.state,
    this.lastAction,
    this.deadline,
  });

  final int version;
  final GameState state;

  /// 이 버전을 만든 행동. 다른 기기가 연출을 보여 주는 데 쓴다.
  final GameAction? lastAction;

  /// 지금 차례가 끝나는 시각(서버 시계). 제한 시간이 없으면 null.
  final DateTime? deadline;
}

/// 서버가 거절했거나 연결에 실패했을 때. [message]는 화면에 그대로 보여 준다.
class BackendException implements Exception {
  const BackendException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 온라인 서버와의 창구. 실제 서버와 테스트용 서버가 같은 인터페이스를 쓴다.
abstract class GameBackend {
  /// 이 기기의 사용자 ID (익명 로그인).
  String get uid;

  Future<Room> createRoom({
    required String name,
    required RuleSet rules,
    required int maxPlayers,
    required bool teamMode,
  });

  /// 이미 들어가 있는 방이면 그대로 돌려준다(다시 접속).
  Future<Room> joinRoom(String code, String name);

  /// 시작 전에 방에서 나간다. 방장이 나가면 다음 사람이 방장이 된다.
  Future<void> leaveRoom(String code);

  /// 방이 없어지면 null이 온다.
  Stream<Room?> watchRoom(String code);

  /// 방장만 부를 수 있다.
  Future<void> startGame(String code);

  /// 게임이 시작되기 전에는 null이 온다.
  Stream<OnlineGame?> watchGame(String code);

  /// 윷을 던진다. 결과는 서버가 정한다.
  Future<void> throwYut(String code, int version);

  Future<void> move(String code, int version, MoveAction action);

  /// 제한 시간이 지난 차례를 대신 진행시킨다. 방 안 누구나 부를 수 있고,
  /// 시간이 안 지났거나 [version]이 이미 바뀌었으면 아무 일도 하지 않는다.
  Future<void> claimTimeout(String code, int version);
}
