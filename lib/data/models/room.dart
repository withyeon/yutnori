/// 방 정보 모델
/// Firestore 문서와 매핑되어 로비 목록·대기방에서 사용

class RoomModel {
  final String id;
  final String title;
  final int maxPlayers;
  final int currentCount;
  /// 'individual' | 'team'
  final String gameMode;
  final String hostUid;
  final List<String> playerUids;
  /// 각 유저가 선택한 캐릭터 인덱스 (uid -> index)
  final Map<String, int> characterSelection;
  final bool gameStarted;

  const RoomModel({
    required this.id,
    required this.title,
    required this.maxPlayers,
    required this.currentCount,
    required this.gameMode,
    required this.hostUid,
    required this.playerUids,
    required this.characterSelection,
    this.gameStarted = false,
  });

  factory RoomModel.fromMap(String id, Map<String, dynamic> map) {
    return RoomModel(
      id: id,
      title: map['title'] as String? ?? '방',
      maxPlayers: (map['maxPlayers'] as num?)?.toInt() ?? 4,
      currentCount: (map['currentCount'] as num?)?.toInt() ?? 0,
      gameMode: map['gameMode'] as String? ?? 'individual',
      hostUid: map['hostUid'] as String? ?? '',
      playerUids: List<String>.from(map['playerUids'] as List? ?? []),
      characterSelection: Map<String, int>.from(
        (map['characterSelection'] as Map?)?.map((k, v) => MapEntry(k.toString(), (v as num).toInt())) ?? {},
      ),
      gameStarted: map['gameStarted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'maxPlayers': maxPlayers,
      'currentCount': currentCount,
      'gameMode': gameMode,
      'hostUid': hostUid,
      'playerUids': playerUids,
      'characterSelection': characterSelection,
      'gameStarted': gameStarted,
    };
  }

  bool get isFull => currentCount >= maxPlayers;
  bool get isTeamMode => gameMode == 'team';
}
