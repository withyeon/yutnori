import '../models/room.dart';
import '../services/firebase_service.dart';

/// 방 만들기, 입장, 퇴장, 목록 조회, 캐릭터 선택, 게임 시작
class RoomRepository {
  final FirebaseService _firebase = FirebaseService();

  /// 방 목록 실시간 스트림 (로비에서 사용)
  Stream<List<RoomModel>> watchRoomList() => _firebase.watchRooms();

  /// 특정 방 실시간 스트림 (대기방에서 사용)
  Stream<RoomModel?> watchRoom(String roomId) => _firebase.watchRoom(roomId);

  Future<String> createRoom({
    required String title,
    required int maxPlayers,
    required String gameMode,
    required String hostUid,
  }) =>
      _firebase.createRoom(
        title: title,
        maxPlayers: maxPlayers,
        gameMode: gameMode,
        hostUid: hostUid,
      );

  Future<void> joinRoom(String roomId, String uid) =>
      _firebase.joinRoom(roomId, uid);

  Future<void> leaveRoom(String roomId, String uid) =>
      _firebase.leaveRoom(roomId, uid);

  Future<void> selectCharacter(String roomId, String uid, int characterIndex) =>
      _firebase.updateCharacterSelection(roomId, uid, characterIndex);

  Future<void> startGame(String roomId, RoomModel room) =>
      _firebase.startGame(roomId, room);
}
