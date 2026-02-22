import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/models/room.dart';
import '../data/repositories/room_repository.dart';
import '../core/constants.dart';

/// 대기방 상태: 현재 방 정보, 캐릭터 선택, 게임 시작
class RoomProvider with ChangeNotifier {
  final RoomRepository _repo = RoomRepository();
  RoomModel? _room;
  StreamSubscription<RoomModel?>? _sub;
  String? _error;
  bool _isStarting = false;

  RoomModel? get room => _room;
  String? get error => _error;
  bool get isStarting => _isStarting;

  /// 대기방 진입 시 구독
  void subscribeRoom(String roomId) {
    _sub?.cancel();
    _sub = _repo.watchRoom(roomId).listen((r) {
      _room = r;
      notifyListeners();
    });
  }

  void disposeSubscription() {
    _sub?.cancel();
    _sub = null;
    _room = null;
  }

  /// 캐릭터 선택 (중복은 Firestore 규칙 또는 서버에서 비활성화)
  Future<void> selectCharacter(String roomId, String uid, int index) async {
    if (index < 0 || index >= 4) return;
    _error = null;
    try {
      await _repo.selectCharacter(roomId, uid, index);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  /// 선택 가능한 캐릭터 인덱스 (이미 선택된 것은 제외)
  Set<int> get selectedIndices {
    if (_room == null) return {};
    return _room!.characterSelection.values.toSet();
  }

  bool isCharacterSelected(int index) => selectedIndices.contains(index);

  /// 방장이 게임 시작
  Future<bool> startGame(String roomId, String uid) async {
    final r = _room;
    if (r == null || r.hostUid != uid) {
      _error = '방장만 시작할 수 있습니다';
      notifyListeners();
      return false;
    }
    if (r.currentCount < AppConstants.roomMinPlayers) {
      _error = '최소 ${AppConstants.roomMinPlayers}명이 필요합니다';
      notifyListeners();
      return false;
    }
    _isStarting = true;
    notifyListeners();
    try {
      await _repo.startGame(roomId, r);
      _isStarting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isStarting = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> leaveRoom(String roomId, String uid) async {
    await _repo.leaveRoom(roomId, uid);
    disposeSubscription();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
