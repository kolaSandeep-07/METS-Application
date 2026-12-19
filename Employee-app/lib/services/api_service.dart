import 'dart:convert';
import 'dart:typed_data';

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

  Future<String> _authorizedToken() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw ApiException('Session expired. Please log in again.');
    }
    return token;
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw ApiException('Unexpected response format from server.');
    } on FormatException {
      throw ApiException('Invalid response received from server.');
    }
  }

  String _detail(Map<String, dynamic> data, String fallback) {
    final detail = data['detail'];
    if (detail is String) return detail;
    if (detail is Map) return detail['message']?.toString() ?? fallback;
    return fallback;
  }

  Future<http.Response> _get(String path) async {
    final token = await _authorizedToken();
    return http
        .get(
          Uri.parse('$baseUrl$path'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 25));
  }

  Future<http.Response> _post(String path, Map<String, dynamic> body) async {
    final token = await _authorizedToken();
    return http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 25));
  }

  Future<Map<String, dynamic>> loginEmployee({
    required String identifier,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'identifier': identifier.trim(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Login failed. Please try again.'));
    }
    final user = data['user'];
    if (user is! Map || !['employee', 'team_lead'].contains(user['role'])) {
      throw ApiException('This account does not have mobile app access.');
    }
    final token = data['access_token'];
    if (token is! String || token.isEmpty) {
      throw ApiException('The server did not return an access token.');
    }
    await _storage.deleteAll();
    await _storage.write(key: 'access_token', value: token);
    await _storage.write(key: 'user_id', value: user['id'].toString());
    await _storage.write(
      key: 'user_name',
      value: user['full_name']?.toString() ?? '',
    );
    await _storage.write(key: 'user_role', value: user['role'].toString());
    return data;
  }

  Future<Map<String, dynamic>> getEmployeeProfile() async {
    final response = await _get('/employees/me');
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Unable to load employee profile.'));
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> _listItems(
    String path,
    String label,
  ) async {
    final response = await _get(path);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Unable to load $label.'));
    }
    final items = data['items'];
    if (items is! List) {
      throw ApiException('Unexpected $label response format.');
    }
    return items
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getVisits() =>
      _listItems('/visit-history/me?skip=0&limit=100', 'visits');

  Future<List<Map<String, dynamic>>> getCustomers({String? search}) {
    final query = <String, String>{
      'skip': '0',
      'limit': '100',
      'is_active': 'true',
    };
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    return _listItems(
      '/customers?${Uri(queryParameters: query).query}',
      'customers',
    );
  }

  Future<List<Map<String, dynamic>>> getRetailers({String? search}) {
    final query = <String, String>{
      'skip': '0',
      'limit': '100',
      'is_active': 'true',
    };
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    return _listItems(
      '/retailers?${Uri(queryParameters: query).query}',
      'retailers',
    );
  }

  Future<Map<String, dynamic>> createVisit({
    int? customerId,
    int? retailerId,
    required DateTime visitDate,
    required String purpose,
    String? notes,
  }) async {
    if ((customerId == null) == (retailerId == null)) {
      throw ApiException('Select exactly one customer or retailer.');
    }
    final payload = <String, dynamic>{
      'visit_date': visitDate.toIso8601String().split('T').first,
      'purpose': purpose,
    };
    if (customerId != null) payload['customer_id'] = customerId;
    if (retailerId != null) payload['retailer_id'] = retailerId;
    if (notes != null && notes.trim().isNotEmpty) {
      payload['notes'] = notes.trim();
    }
    final response = await _post('/visits', payload);
    final data = _decode(response);
    if (response.statusCode != 201) {
      throw ApiException(_detail(data, 'Unable to create visit.'));
    }
    return data;
  }

  Future<Map<String, dynamic>> updateVisit({
    required int visitId,
    required DateTime visitDate,
    required String purpose,
    String? notes,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/visits/$visitId'),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${await _authorizedToken()}',
          },
          body: jsonEncode({
            'visit_date': visitDate.toIso8601String().split('T').first,
            'purpose': purpose,
            'notes': notes,
          }),
        )
        .timeout(const Duration(seconds: 25));
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Unable to update visit.'));
    }
    return data;
  }

  Future<Map<String, dynamic>> submitVisit(int visitId) async {
    final response = await _post('/visits/$visitId/submit', {});
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Unable to submit visit.'));
    }
    return data;
  }

  Future<Map<String, dynamic>> uploadVisitEvidence({
    required int visitId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final token = await _authorizedToken();
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('$baseUrl/visits/$visitId/evidence'),
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: fileName),
          );
    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    final data = _decode(response);
    if (response.statusCode != 201) {
      throw ApiException(_detail(data, 'Unable to upload visit photo.'));
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> getAttendanceHistory({
    String? month,
  }) async {
    final path = month == null
        ? '/attendance/my-history'
        : '/attendance/my-history?month=$month';
    final response = await _get(path);
    final data = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode != 200) {
      final message = data is Map ? data['detail']?.toString() : null;
      throw ApiException(message ?? 'Unable to load attendance history.');
    }
    if (data is! List) {
      throw ApiException('Unexpected attendance response format.');
    }
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getMyTargets({String? month}) async {
    final path = month == null ? '/targets/my' : '/targets/my?month=$month';
    final response = await _get(path);
    final data = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode != 200) {
      final message = data is Map ? data['detail']?.toString() : null;
      throw ApiException(message ?? 'Unable to load targets.');
    }
    if (data is! List) {
      throw ApiException('Unexpected targets response format.');
    }
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> getMyPerformance() async {
    final response = await _get('/performance/me');
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw ApiException(_detail(data, 'Unable to load performance.'));
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> getMySalaryStatements() async {
    final response = await _get('/payroll/me/statements?skip=0&limit=50');
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw ApiException('Invalid salary statement response from server.');
    }
    if (response.statusCode != 200) {
      final detail = data is Map ? data['detail']?.toString() : null;
      throw ApiException(detail ?? 'Unable to load salary statements.');
    }
    if (data is! List) throw ApiException('Unexpected salary statement response.');
    return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<String?> getToken() => _storage.read(key: 'access_token');
  Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async => _storage.deleteAll();
}

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
