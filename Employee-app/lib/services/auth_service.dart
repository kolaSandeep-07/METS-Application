import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthService {
  // Android emulator address. Change this for a physical device.
  static const String baseUrl = 'http://10.0.2.2:8000';

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/login');

    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email.trim(),
          'password': password,
        }),
      );

      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        final token = data['access_token'] as String?;
        final user = data['user'] as Map<String, dynamic>?;

        if (token == null || user == null) {
          throw Exception('Invalid login response from server.');
        }

        await _storage.write(key: 'access_token', value: token);
        await _storage.write(
          key: 'user',
          value: jsonEncode(user),
        );

        return user;
      }

      final detail = data['detail'] ?? 'Login failed.';
      throw Exception(detail.toString());
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception(
        'Cannot connect to the backend. Check that the server is running.',
      );
    }
  }

  static Future<String?> getToken() {
    return _storage.read(key: 'access_token');
  }

  static Future<Map<String, dynamic>?> getUser() async {
    final value = await _storage.read(key: 'user');
    if (value == null) return null;

    return jsonDecode(value) as Map<String, dynamic>;
  }

  static Future<void> logout() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'user');
  }
}
