import 'dart:async';

import 'package:yut_engine/yut_engine.dart';

import '../game/game_controller.dart';
import 'backend.dart';

/// 온라인 방의 한 판. 서버의 상태를 따라가며 연출을 보여 주고,
/// 내 차례의 입력을 서버로 보낸다.
class OnlineGameController extends GameController {
  OnlineGameController({
    required this.backend,
    required this.room,
    required OnlineGame initial,
    required this.teams,
    this.throwDuration = const Duration(milliseconds: 1100),
    this.stepDuration = const Duration(milliseconds: 220),
    this.timeoutStagger = const Duration(milliseconds: 1500),
  }) : _state = initial.state,
       _version = initial.version,
       _deadline = initial.deadline,
       _mySeat = room.seatOf(backend.uid) {
    _subscription = backend.watchGame(room.code).listen(_enqueue);
    _armTimeout();
  }

  final GameBackend backend;
  final Room room;

  @override
  final List<TeamInfo> teams;
  final Duration throwDuration;
  final Duration stepDuration;

  /// 시간 초과를 여러 기기가 한꺼번에 알리지 않도록 자리마다 두는 간격.
  final Duration timeoutStagger;

  final int _mySeat;
  late final StreamSubscription<OnlineGame?> _subscription;
  Future<void> _queue = Future.value();
  Timer? _timeoutTimer;

  GameState _state;
  int _version;
  DateTime? _deadline;
  ThrowOutcome? _lastThrow;
  int _throwSerial = 0;
  MovingToken? _token;
  bool _animating = false;
  bool _sending = false;
  String? _message;
  bool _disposed = false;

  @override
  GameState get state => _state;
  @override
  ThrowOutcome? get lastThrow => _lastThrow;
  @override
  int get throwSerial => _throwSerial;
  @override
  MovingToken? get movingToken => _token;
  @override
  bool get busy => _animating || _sending;
  @override
  bool get localTurn =>
      _state.phase != Phase.finished && _state.seat == _mySeat;
  @override
  String? get message => _message;

  /// 서버에서 받은 마지막 버전.
  int get version => _version;

  @override
  Future<void> throwYut() async {
    if (canThrow) await _send(() => backend.throwYut(room.code, _version));
  }

  @override
  Future<void> move(MoveOption option) async {
    if (busy || !localTurn || state.phase != Phase.moving) return;
    await _send(() => backend.move(room.code, _version, MoveAction.of(option)));
  }

  /// 서버에 보내고, 그 결과가 스트림으로 돌아와 화면에 반영될 때까지 입력을 막는다.
  Future<void> _send(Future<void> Function() request) async {
    final sentAt = _version;
    _sending = true;
    _message = null;
    _notify();
    try {
      await request();
    } on BackendException catch (e) {
      _message = e.message;
      _sending = false;
      _notify();
      return;
    }
    // 스트림이 먼저 도착해 이미 반영됐을 수도 있다.
    if (_version > sentAt && !_animating) {
      _sending = false;
      _notify();
    }
  }

  void _enqueue(OnlineGame? game) {
    if (game == null) return;
    _queue = _queue.then((_) => _disposed ? null : _follow(game));
  }

  Future<void> _follow(OnlineGame game) async {
    if (game.version <= _version) return;
    final action = game.lastAction;
    List<GameEvent> events = const [];

    // 바로 다음 버전이면 같은 엔진으로 따라 두며 연출을 보여 준다.
    if (game.version == _version + 1 && action != null) {
      _animating = true;
      try {
        events = apply(_state, action).events;
        switch (action) {
          case ThrowAction(:final outcome):
            _lastThrow = outcome;
            _throwSerial++;
            _notify();
            await Future<void>.delayed(throwDuration);
          case MoveAction():
            final option = events.whereType<MovedEvent>().first.option;
            await _animateMove(option);
        }
      } on IllegalActionError {
        // 내 상태와 맞지 않는 행동이면 연출 없이 서버 상태를 따른다.
        events = const [];
      }
    }

    _token = null;
    _state = game.state;
    _version = game.version;
    _deadline = game.deadline;
    _message = describeEvents(events, teams);
    _animating = false;
    _sending = false;
    _notify();
    _armTimeout();
  }

  Future<void> _animateMove(MoveOption option) async {
    final team = _state.team;
    MovingToken at(int node) => MovingToken(
      team: team,
      count: option.count,
      node: node,
      hiddenNode: option.fromNode,
    );
    _token = at(option.fromNode ?? Board.start);
    _notify();
    for (final node in option.path) {
      await Future<void>.delayed(stepDuration);
      _token = at(node);
      _notify();
    }
    await Future<void>.delayed(stepDuration);
  }

  /// 제한 시간이 지나면 서버에 알려 차례를 넘기게 한다. 차례인 사람에게서
  /// 먼 자리일수록 조금 늦게 알려, 보통은 한 기기만 요청하게 된다.
  void _armTimeout() {
    _timeoutTimer?.cancel();
    final deadline = _deadline;
    if (deadline == null || _state.phase == Phase.finished || _mySeat < 0) {
      return;
    }
    final seats = _state.seatTeams.length;
    final distance = (_mySeat - _state.seat) % seats;
    final rank = distance == 0 ? seats : distance;
    final wait = deadline.difference(DateTime.now()) + timeoutStagger * rank;
    final version = _version;
    _timeoutTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
      if (_disposed || _version != version) return;
      try {
        await backend.claimTimeout(room.code, version);
      } on BackendException {
        // 다른 기기가 먼저 처리했으면 스트림으로 새 상태가 온다.
      }
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timeoutTimer?.cancel();
    _subscription.cancel();
    super.dispose();
  }
}
