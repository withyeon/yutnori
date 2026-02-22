import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/room.dart';
import '../models/game_state.dart';
import '../models/yut_result.dart';
import '../../core/constants.dart';

/// Firebase 직접 연동: 익명 로그인, Firestore 방/게임 문서 CRUD
/// Repository에서 이 서비스를 사용합니다.
class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  FirebaseAuth get auth => _auth;
  FirebaseFirestore get firestore => _firestore;

  // ---------- 익명 로그인 ----------
  /// 앱 실행 시 호출. 이미 로그인되어 있으면 그대로, 아니면 익명 생성
  Future<User?> signInAnonymously() async {
    if (_auth.currentUser != null) return _auth.currentUser;
    final cred = await _auth.signInAnonymously();
    return cred.user;
  }

  User? get currentUser => _auth.currentUser;

  // ---------- 방(로비) ----------
  static const String _roomsCollection = 'rooms';

  Future<String> createRoom({
    required String title,
    required int maxPlayers,
    required String gameMode,
    required String hostUid,
  }) async {
    final ref = _firestore.collection(_roomsCollection).doc();
    await ref.set({
      'title': title,
      'maxPlayers': maxPlayers,
      'currentCount': 1,
      'gameMode': gameMode,
      'hostUid': hostUid,
      'playerUids': [hostUid],
      'characterSelection': <String, int>{},
      'gameStarted': false,
    });
    return ref.id;
  }

  Future<void> joinRoom(String roomId, String uid) async {
    final ref = _firestore.collection(_roomsCollection).doc(roomId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('방이 없습니다');
      final data = snap.data()!;
      final list = List<String>.from(data['playerUids'] as List);
      final max = (data['maxPlayers'] as num).toInt();
      if (list.length >= max) throw Exception('방이 가득 찼습니다');
      if (list.contains(uid)) return;
      list.add(uid);
      tx.update(ref, {'playerUids': list, 'currentCount': list.length});
    });
  }

  Future<void> leaveRoom(String roomId, String uid) async {
    final ref = _firestore.collection(_roomsCollection).doc(roomId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;
      final list = List<String>.from(data['playerUids'] as List);
      list.remove(uid);
      final selection = Map<String, dynamic>.from(data['characterSelection'] as Map? ?? {});
      selection.remove(uid);
      if (list.isEmpty) {
        tx.delete(ref);
        return;
      }
      final newHost = data['hostUid'] == uid ? list.first : data['hostUid'];
      tx.update(ref, {
        'playerUids': list,
        'currentCount': list.length,
        'hostUid': newHost,
        'characterSelection': selection,
      });
    });
  }

  Stream<List<RoomModel>> watchRooms() {
    return _firestore
        .collection(_roomsCollection)
        .where('gameStarted', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => RoomModel.fromMap(d.id, d.data()))
            .toList());
  }

  Stream<RoomModel?> watchRoom(String roomId) {
    return _firestore.collection(_roomsCollection).doc(roomId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return RoomModel.fromMap(snap.id, snap.data()!);
    });
  }

  Future<void> updateCharacterSelection(String roomId, String uid, int characterIndex) async {
    await _firestore.collection(_roomsCollection).doc(roomId).update({
      'characterSelection.$uid': characterIndex,
    });
  }

  /// 방장이 게임 시작 시: gameStarted = true 로 바꾸고, 게임 상태 문서 생성
  Future<void> startGame(String roomId, RoomModel room) async {
    final ref = _firestore.collection(_roomsCollection).doc(roomId);
    final gameRef = _firestore.collection('games').doc(roomId);

    // 팀전 4인: 턴 순서 A→B→A→B (인덱스 0,1 = A팀, 2,3 = B팀)
    final turnOrder = room.isTeamMode && room.playerUids.length == 4
        ? [
            room.playerUids[0],
            room.playerUids[2],
            room.playerUids[1],
            room.playerUids[3],
          ]
        : room.playerUids;
    final pieceCount = room.isTeamMode ? 2 : 4;
    final allPieces = List.generate(pieceCount, (_) => TeamPieces(
      pieces: List.generate(AppConstants.piecesPerPlayer, (i) => const PiecePosition(nodeIndex: 0, isFinished: false)),
    ));

    await _firestore.runTransaction((tx) async {
      tx.update(ref, {'gameStarted': true});
      tx.set(gameRef, {
        'roomId': roomId,
        'gameMode': room.gameMode,
        'playerCount': turnOrder.length,
        'turnOrder': turnOrder,
        'allPieces': allPieces.map((t) => {
          'pieces': t.pieces.map((p) => {'nodeIndex': p.nodeIndex, 'isFinished': p.isFinished}).toList(),
        }).toList(),
        'currentTurn': {
          'turnIndex': 0,
          'currentUid': turnOrder.first,
          'hasExtraThrow': false,
          'turnStartedAt': FieldValue.serverTimestamp(),
        },
        'lastYutResult': null,
        'winnerUid': null,
      });
    });
  }

  // ---------- 게임 상태 ----------
  static const String _gamesCollection = 'games';

  Stream<GameState?> watchGame(String roomId) {
    return _firestore.collection(_gamesCollection).doc(roomId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return _gameStateFromMap(roomId, snap.data()!);
    });
  }

  GameState _gameStateFromMap(String roomId, Map<String, dynamic> map) {
    final turnOrder = List<String>.from(map['turnOrder'] as List? ?? []);
    final allPiecesRaw = map['allPieces'] as List? ?? [];
    final allPieces = allPiecesRaw.map((t) {
      final pieces = (t['pieces'] as List? ?? []).map((p) => PiecePosition(
        nodeIndex: (p['nodeIndex'] as num?)?.toInt() ?? 0,
        isFinished: p['isFinished'] as bool? ?? false,
      )).toList();
      return TeamPieces(pieces: pieces);
    }).toList();

    TurnInfo? currentTurn;
    final ct = map['currentTurn'] as Map<String, dynamic>?;
    if (ct != null) {
      currentTurn = TurnInfo(
        turnIndex: (ct['turnIndex'] as num?)?.toInt() ?? 0,
        currentUid: ct['currentUid'] as String? ?? '',
        hasExtraThrow: ct['hasExtraThrow'] as bool? ?? false,
        turnStartedAt: (ct['turnStartedAt'] as Timestamp?)?.toDate(),
      );
    }

    YutResult? lastYutResult;
    final ly = map['lastYutResult'] as Map<String, dynamic>?;
    if (ly != null) {
      final typeStr = ly['type'] as String?;
      final sticks = List<bool>.from(ly['sticks'] as List? ?? []);
      final type = _yutTypeFromString(typeStr);
      if (type != null) lastYutResult = YutResult(type: type, sticks: sticks);
    }

    return GameState(
      roomId: roomId,
      gameMode: map['gameMode'] as String? ?? 'individual',
      playerCount: (map['playerCount'] as num?)?.toInt() ?? turnOrder.length,
      turnOrder: turnOrder,
      allPieces: allPieces,
      currentTurn: currentTurn,
      lastYutResult: lastYutResult,
      winnerUid: map['winnerUid'] as String?,
    );
  }

  String _yutTypeToString(YutResultType t) {
    switch (t) {
      case YutResultType.backDo: return 'backDo';
      case YutResultType.do_: return 'do';
      case YutResultType.geol: return 'geol';
      case YutResultType.gul: return 'gul';
      case YutResultType.yut: return 'yut';
      case YutResultType.mo: return 'mo';
    }
  }

  YutResultType? _yutTypeFromString(String? s) {
    switch (s) {
      case 'backDo': return YutResultType.backDo;
      case 'do': return YutResultType.do_;
      case 'geol': return YutResultType.geol;
      case 'gul': return YutResultType.gul;
      case 'yut': return YutResultType.yut;
      case 'mo': return YutResultType.mo;
      default: return null;
    }
  }

  Future<void> updateGameState(
    String roomId, {
    List<TeamPieces>? allPieces,
    TurnInfo? currentTurn,
    YutResult? lastYutResult,
    String? winnerUid,
  }) async {
    final ref = _firestore.collection(_gamesCollection).doc(roomId);
    final updates = <String, dynamic>{};
    if (allPieces != null) {
      updates['allPieces'] = allPieces.map((t) => {
        'pieces': t.pieces.map((p) => {'nodeIndex': p.nodeIndex, 'isFinished': p.isFinished}).toList(),
      }).toList();
    }
    if (currentTurn != null) {
      updates['currentTurn'] = {
        'turnIndex': currentTurn.turnIndex,
        'currentUid': currentTurn.currentUid,
        'hasExtraThrow': currentTurn.hasExtraThrow,
        'turnStartedAt': currentTurn.turnStartedAt != null ? Timestamp.fromDate(currentTurn.turnStartedAt!) : FieldValue.serverTimestamp(),
      };
    }
    if (lastYutResult != null) {
      updates['lastYutResult'] = {
        'type': _yutTypeToString(lastYutResult.type),
        'sticks': lastYutResult.sticks,
      };
    }
    if (winnerUid != null) updates['winnerUid'] = winnerUid;
    await ref.update(updates);
  }
}
