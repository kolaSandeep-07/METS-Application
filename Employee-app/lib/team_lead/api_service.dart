import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class TeamLeadApiException implements Exception {
  const TeamLeadApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class TeamLeadApiService {
  TeamLeadApiService._();
  static final TeamLeadApiService instance = TeamLeadApiService._();
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'identifier': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw TeamLeadApiException(_message(data, 'Login failed.'));
    }
    final user = data['user'];
    if (user is! Map<String, dynamic> || user['role'] != 'team_lead') {
      throw const TeamLeadApiException(
        'This account is not registered as a Team Lead.',
      );
    }
    final token = data['access_token'];
    if (token is! String || token.isEmpty) {
      throw const TeamLeadApiException(
        'The server did not return an access token.',
      );
    }
    await _storage.write(key: 'team_lead_access_token', value: token);
    await _storage.write(key: 'team_lead_user', value: jsonEncode(user));
    return user;
  }

  Future<Map<String, dynamic>> getMe() async {
    final data = await _get('/auth/me');
    if (data['role'] != 'team_lead') {
      throw const TeamLeadApiException(
        'This session is not a Team Lead account.',
      );
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> getTeamEmployees() =>
      _getList('/team-leads/me/employees');
  Future<Map<String, dynamic>> getAttendanceSummary() =>
      _get('/team-leads/attendance-summary');
  Future<List<Map<String, dynamic>>> getTeamLeaveRequests() =>
      _getList('/leaves/team-requests');
  Future<List<Map<String, dynamic>>> getTeamAttendance({String? date}) =>
      _getList(
        '/team-leads/attendance',
        query: date == null ? null : {'attendance_date': date},
      );
  Future<List<Map<String, dynamic>>> getVisitHistory({
    String? status,
    int skip = 0,
    int limit = 100,
  }) => _getList(
    '/visit-history/team',
    query: {'status': status ?? '', 'skip': '$skip', 'limit': '$limit'}
      ..removeWhere((k, v) => v.isEmpty),
    itemsKey: 'items',
  );
  Future<List<Map<String, dynamic>>> getPendingApprovals({
    int skip = 0,
    int limit = 100,
  }) => _getList(
    '/approvals/pending',
    query: {'skip': '$skip', 'limit': '$limit'},
    itemsKey: 'items',
  );
  Future<Map<String, dynamic>> approveVisit(int id) =>
      _post('/approvals/$id/approve', const {});
  Future<Map<String, dynamic>> rejectVisit(int id, String reason) =>
      _post('/approvals/$id/reject', {'reason': reason});
  Future<Map<String, dynamic>> requestCorrection(int id, String reason) =>
      _post('/approvals/$id/request-correction', {'reason': reason});
  Future<List<Map<String, dynamic>>> getTeamPerformance() =>
      _getList('/performance/team', itemsKey: 'members');
  Future<List<Map<String, dynamic>>> getEmployeeAttendance(
    int id, {
    String? startDate,
    String? endDate,
  }) => _getList(
    '/team-leads/employees/$id/attendance-history',
    query: {'start_date': startDate ?? '', 'end_date': endDate ?? ''}
      ..removeWhere((k, v) => v.isEmpty),
  );


  Future<List<Map<String, dynamic>>> getMyAttendanceHistory() =>
      _getList('/team-leads/attendance/me');

  Future<Map<String, dynamic>> submitMyAttendanceAction({
    required bool checkIn,
    required double latitude,
    required double longitude,
    required Uint8List selfieBytes,
  }) async {
    final token = await _token();
    final uri = Uri.parse(
      '$baseUrl/team-leads/attendance/me/${checkIn ? 'check-in' : 'check-out'}',
    ).replace(queryParameters: {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
    });
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(http.MultipartFile.fromBytes(
        'selfie_image',
        selfieBytes,
        filename: 'team-lead-attendance-selfie.jpg',
      ));
    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TeamLeadApiException(
        _message(data, 'Attendance verification could not be completed.'),
      );
    }
    return data;
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final token = await _token();
    final response = await http
        .get(
          Uri.parse('$baseUrl$path'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TeamLeadApiException(_message(data, 'Request failed.'));
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, {
    Map<String, String>? query,
    String? itemsKey,
  }) async {
    final token = await _token();
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final response = await http
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 20));
    final decoded = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TeamLeadApiException(
        _message(decoded, 'Unable to load requested data.'),
      );
    }
    final value = itemsKey == null
        ? decoded
        : (decoded as Map<String, dynamic>)[itemsKey];
    if (value is! List) {
      throw const TeamLeadApiException(
        'The server returned an unexpected list response.',
      );
    }
    return value.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final token = await _token();
    final response = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TeamLeadApiException(
        _message(data, 'The action could not be saved.'),
      );
    }
    return data;
  }

  Future<String> _token() async {
    final token =
        await _storage.read(key: 'access_token') ??
        await _storage.read(key: 'team_lead_access_token');
    if (token == null || token.isEmpty) {
      throw const TeamLeadApiException('Session expired. Please log in again.');
    }
    return token;
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final value = jsonDecode(response.body);
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      // Keep the API error handler resilient when the server returns non-JSON.
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      throw const TeamLeadApiException(
        'The server returned an invalid response.',
      );
    }
    return {'detail': 'Server error'};
  }

  String _message(dynamic data, String fallback) {
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) return detail;
    }
    return fallback;
  }

  Future<void> logout() async {
    await _storage.deleteAll();
  }
}
