
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<Map<String, dynamic>> _decodeResponse(
    http.Response response,
  ) async {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      throw ApiException('Unexpected response format from server.');
    } on FormatException {
      throw ApiException('Invalid response received from server.');
    }
  }

  Future<Map<String, dynamic>> loginEmployee({
    required String identifier,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/login');

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'identifier': identifier.trim(),
        'password': password,
      }),
    ).timeout(const Duration(seconds: 20));

    final data = await _decodeResponse(response);

    if (response.statusCode != 200) {
      final detail = data['detail'];

      throw ApiException(
        detail is String ? detail : 'Login failed. Please try again.',
      );
    }

    final user = data['user'];

    if (user is! Map || user['role'] != 'employee') {
      throw ApiException('This account is not an employee account.');
    }

    final token = data['access_token'];

    if (token is! String || token.isEmpty) {
      throw ApiException('The server did not return an access token.');
    }

    await _storage.write(key: 'access_token', value: token);
    await _storage.write(key: 'user_id', value: user['id'].toString());
    await _storage.write(
      key: 'user_name',
      value: user['full_name']?.toString() ?? '',
    );

    return data;
  }

  Future<Map<String, dynamic>> getEmployeeProfile() async {
    final token = await getToken();

    if (token == null || token.isEmpty) {
      throw ApiException('Session expired. Please log in again.');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/employees/me'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    final data = await _decodeResponse(response);

    if (response.statusCode != 200) {
      final detail = data['detail'];

      throw ApiException(
        detail is String ? detail : 'Unable to load employee profile.',
      );
    }

    return data;
  }

  Future<List<Map<String, dynamic>>> getVisits() async {
    final token = await getToken();

    if (token == null || token.isEmpty) {
      throw ApiException('Session expired. Please log in again.');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/visits?skip=0&limit=100'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 20));

    final data = await _decodeResponse(response);

    if (response.statusCode != 200) {
      final detail = data['detail'];

      throw ApiException(
        detail?.toString() ?? 'Unable to load visits.',
      );
    }

    final items = data['items'];

    if (items is! List) {
      throw ApiException('Unexpected visits response format.');
    }

    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<String?> getToken() {
    return _storage.read(key: 'access_token');
  }

  Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    await _storage.deleteAll();
  }
}

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
