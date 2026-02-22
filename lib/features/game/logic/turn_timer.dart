import 'dart:async';
import '../../../../core/constants.dart';

/// 턴 제한 시간(15초) 타이머
/// 시간 초과 시 onTimeout 콜백 호출 (AI 자동 플레이 트리거)
class TurnTimer {
  Timer? _timer;
  int _remainingSeconds = AppConstants.turnTimeoutSeconds;

  int get remainingSeconds => _remainingSeconds;

  /// 매 초마다 onTick(남은 초), 0이 되면 onTimeout() 호출 후 정지
  void start({
    required void Function(int remaining) onTick,
    required void Function() onTimeout,
  }) {
    _remainingSeconds = AppConstants.turnTimeoutSeconds;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _remainingSeconds--;
      onTick(_remainingSeconds);
      if (_remainingSeconds <= 0) {
        _timer?.cancel();
        _timer = null;
        onTimeout();
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
