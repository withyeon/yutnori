import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase/supabase.dart';

import 'backend.dart';
import 'supabase_backend.dart';

/// 온라인 서버 주소와 공개 키.
///
/// 공개 키는 앱에 넣어도 되는 값이다. 이 키로는 서버 함수(yut_*)만 부를 수 있고
/// 테이블은 직접 읽거나 쓸 수 없다. 빌드할 때 `--dart-define`으로 바꿀 수 있다.
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://kpxxejyuxfgfukwgajmc.supabase.co',
);
const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_W9d4ezFvUKFF2F-aJB4B6A_l0Ki4fBf',
);

const _secretKey = 'yutnori.device_secret';

/// 온라인 서버에 연결한다. 서버 설정이 없으면 null이고, 온라인 메뉴는 막힌다.
Future<GameBackend?> connectOnline() async {
  if (supabaseUrl.isEmpty || supabaseKey.isEmpty) return null;
  try {
    final secret = await _deviceSecret();
    final client = SupabaseClient(supabaseUrl, supabaseKey);
    return SupabaseBackend(link: SupabaseLink(client), secret: secret);
  } catch (_) {
    return null;
  }
}

/// 이 기기를 알아보는 비밀 값. 처음 한 번 만들어 기기에 저장해 둔다.
/// 앱을 껐다 켜도 같은 사람으로 방에 돌아올 수 있다.
Future<String> _deviceSecret() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(_secretKey);
  if (saved != null && saved.length >= 32) return saved;
  final random = Random.secure();
  final created = [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  await prefs.setString(_secretKey, created);
  return created;
}
