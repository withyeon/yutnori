import '../services/firebase_service.dart';

/// 인증(익명 로그인) 담당
/// 앱 시작 시 한 번 호출하여 로비 진입 가능하게 함
class AuthRepository {
  final FirebaseService _firebase = FirebaseService();

  Future<String?> ensureAnonymousLogin() async {
    final user = await _firebase.signInAnonymously();
    return user?.uid;
  }

  String? get currentUid => _firebase.currentUser?.uid;
}
