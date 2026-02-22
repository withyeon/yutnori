import 'package:flutter/foundation.dart';
import '../data/repositories/auth_repository.dart';

/// 익명 로그인 상태 관리
/// 로그인 성공 시 uid 보유, 실패 시 null
class AuthProvider with ChangeNotifier {
  final AuthRepository _repo = AuthRepository();
  String? _uid;
  bool _isLoading = true;
  String? _error;

  String? get uid => _uid;
  bool get isLoggedIn => _uid != null;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// 앱 시작 시 호출: 익명 로그인 후 로비 진입 가능하게 함
  Future<void> ensureLogin() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _uid = await _repo.ensureAnonymousLogin();
    } catch (e) {
      _error = e.toString();
      _uid = null;
    }
    _isLoading = false;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
