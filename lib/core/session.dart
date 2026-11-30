import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Session {
  static const _storage = FlutterSecureStorage();
  static String? token;
  static Map<String, dynamic>? user;

  static Future<void> load() async {
    token = await _storage.read(key: 'auth_token');
    final id = await _storage.read(key: 'user_id');
    final phone = await _storage.read(key: 'user_phone');
    final first = await _storage.read(key: 'user_first_name');
    final role = await _storage.read(key: 'user_role');
    if (id != null) {
      user = {
        'id': int.tryParse(id) ?? 0,
        'phone': phone ?? '',
        'first_name': first ?? '',
        'role': role ?? 'customer',
      };
    }
  }

  static Future<void> save(String newToken, Map<String, dynamic> profile) async {
    token = newToken;
    user = profile;
    await _storage.write(key: 'auth_token', value: newToken);
    await _storage.write(key: 'user_id', value: '${profile['id'] ?? ''}');
    await _storage.write(key: 'user_phone', value: '${profile['phone'] ?? ''}');
    await _storage.write(key: 'user_first_name', value: '${profile['first_name'] ?? ''}');
    await _storage.write(key: 'user_role', value: '${profile['role'] ?? 'customer'}');
  }

  static Future<void> clear() async {
    token = null;
    user = null;
    await _storage.deleteAll();
  }
}
