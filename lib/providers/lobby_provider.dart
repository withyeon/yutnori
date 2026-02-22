import 'package:flutter/foundation.dart';
import '../data/models/room.dart';
import '../data/repositories/room_repository.dart';
import '../core/constants.dart';

/// 로비 상태: 방 목록, 방 만들기/입장
class LobbyProvider with ChangeNotifier {
  final RoomRepository _repo = RoomRepository();
  List<RoomModel> _rooms = [];
  bool _isLoading = false;
  String? _error;

  List<RoomModel> get rooms => _rooms;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// 방 목록 실시간 구독 (로비 화면에서 호출)
  void subscribeRooms() {
    _repo.watchRoomList().listen((list) {
      _rooms = list;
      notifyListeners();
    });
  }

  /// 방 만들기: 최대 인원(2~4), 게임 모드(개인/팀)
  Future<String?> createRoom({
    required String hostUid,
    required String title,
    int maxPlayers = 4,
    String gameMode = 'individual',
  }) async {
    if (maxPlayers < AppConstants.roomMinPlayers ||
        maxPlayers > AppConstants.roomMaxPlayers) {
      _error = '인원은 ${AppConstants.roomMinPlayers}~${AppConstants.roomMaxPlayers}명이어야 합니다';
      notifyListeners();
      return null;
    }
    if (maxPlayers == 4 && gameMode != 'individual' && gameMode != 'team') {
      _error = '게임 모드는 individual 또는 team 이어야 합니다';
      notifyListeners();
      return null;
    }
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final roomId = await _repo.createRoom(
        title: title,
        maxPlayers: maxPlayers,
        gameMode: gameMode,
        hostUid: hostUid,
      );
      _isLoading = false;
      notifyListeners();
      return roomId;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// 방 입장
  Future<bool> joinRoom(String roomId, String uid) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.joinRoom(roomId, uid);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
